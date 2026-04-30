// ─── Include Guard ───────────────────────────────────────────────────────────

`ifndef ASYNCF_DRIVER__SV     // If this macro is NOT defined yet (prevents double-inclusion)
`define ASYNCF_DRIVER__SV     // Define the macro so this file won't be included twice

// ─── Class Declaration ───────────────────────────────────────────────────────

// Declare a UVM driver class that sends asyncf_transaction items to the DUT
//extends inherits from uvm_driver, which provides the sequencer interface and basic driver functionality
class asyncf_driver extends uvm_driver#(asyncf_transaction);

   // Virtual interface handle — drivers live in class-space (no hardware),
   // so a virtual interface is used as a "pointer" to the actual DUT wires
   virtual up_if up_if;

   // Flag: 1 = no active transaction in progress, 0 = currently driving a packet

   logic no_tr = 1'b0;

   // Registers this class with the UVM factory. This allows the testbench to swap this driver for a different one at runtime without changing any code — useful for reuse and testing.
   `uvm_component_utils(asyncf_driver)

   // Constructor — standard UVM component constructor signature
   /*

   uvm_top
  └── test
        └── env
              └── agent
                    ├── asyncf_driver    ← component
                    ├── monitor          ← component
                    └── sequencer        ← component

   The driver needs parent because it's a component — it has a fixed position in the tree. 
   The transaction doesn't because it's just data that floats around.
   */
   function new(string name = "asyncf_driver", uvm_component parent = null);
      super.new(name, parent);   // Call the parent class (uvm_driver) constructor
   endfunction

   // ─── Build Phase ─────────────────────────────────────────────────────────
   //virtual here means "child classes can override this function"
   /*

   test.build_phase()      runs first  (top of tree)
      env.build_phase()     runs second
         agent.build_phase() runs third
            driver.build_phase() runs last (bottom of tree)

   */
   virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase);  // Run uvm_driver's build_phase first to set up the interface

      // Retrieve the virtual interface from the UVM config DB.
      /*
         #(virtual up_if)	Type of thing being stored/retrieved
         this	Who is asking (scope)
         ""	Sub-scope string (empty = anywhere)
         "up_if"	The key name to look up
         up_if	Variable to store the result in
      */
      // If it was never set (e.g. testbench forgot to call set()), fatal-out immediately.
      if(!uvm_config_db#(virtual up_if)::get(this, "", "up_if", up_if))
         `uvm_fatal("asyncf_driver", "virtual interface must be set for up_if!!!")
   endfunction

   // ─── Task Prototypes (implemented outside the class body below) ──────────

   extern task main_phase(uvm_phase phase);      // Main stimulus loop
   extern task drive_one_pkt(asyncf_transaction tr); // Drive a single transaction
   extern task drive_nothing();                  // Drive idle (winc=0) when no transaction

endclass

// ─── main_phase ──────────────────────────────────────────────────────────────

task asyncf_driver::main_phase(uvm_phase phase);
   up_if.wdata <= 8'b0;      // Initialise write-data bus to 0
   up_if.winc  <= 1'b0;      // Deassert write-increment (no write yet)

   // Wait until reset is de-asserted (wrst_n goes high) before driving anything
   while(!up_if.wrst_n)
      @(posedge up_if.wclk); // Sample on each rising write-clock edge

   // Run two threads in parallel, forever:
   fork
       // Thread 1 — Transaction loop: pull items from the sequencer and drive them
       while(1) begin
          seq_item_port.get_next_item(req); // the pipe connecting sequencer to driver, built into uvm_driver Block until sequencer provides another transaction. req is a built in variable from uvm driver
          no_tr = 1'b0;                     // Mark: we ARE driving a packet right now
          drive_one_pkt(req);               // Drive the packet onto the interface
          no_tr = 1'b1;                     // Mark: packet is done, no active transaction
          seq_item_port.item_done();        // Tell the sequencer we finished with this item
       end

       // Thread 2 — Idle manager: continuously drives winc=0 between transactions
       while (1) begin
           drive_nothing();   // On every clock when no_tr==1, pull winc low
       end
   join                       // Both threads run forever (join never returns)
endtask

// ─── drive_one_pkt ───────────────────────────────────────────────────────────

task asyncf_driver::drive_one_pkt(asyncf_transaction tr);
   byte unsigned data_q[];   // Dynamic array to hold the packed bytes of the transaction 8 bytes
   int  data_size;           // Number of bytes to drive

   // pack_bytes() serialises all transaction fields into data_q and returns total bits.
   // Dividing by 8 converts bits → bytes.
   /*

   wclk:   __|‾‾|__|‾‾|__|‾‾|__|‾‾|__
              ↑        ↑
           for loop  for loop
           waits      waits
           here       here

Case 1 — FIFO not full (first try):
              ↑
              wait (for loop)
              check wfull → not full
              drive wdata + winc immediately
              break
              → data stable for full clock period ✓

Case 2 — FIFO full (needs retry):
              ↑
              wait (for loop)
              check wfull → FULL
              winc = 0
                   ↑
                   wait (backpressure)
                   check wfull → not full now
                   drive wdata + winc immediately
                   break
                   → data still stable for full clock period ✓


   */
   data_size = tr.pack_bytes(data_q) / 8; // pack_bytes() returns total bits, divide by 8 to get bytes

   // Loop over each byte in the packed transaction
   for ( int i = 0; i < data_size; i++ ) begin
      @(posedge up_if.wclk);   // Wait for a rising clock edge before each byte

      // Backpressure loop: keep trying until the FIFO has space
      while(1) begin
        if (up_if.wfull) begin
            // FIFO is full — deassert winc and wait another clock before retrying
            up_if.winc <= 1'b0;
            @(posedge up_if.wclk);
        end
        else begin
          // FIFO has space — assert winc and put the data byte on the bus, then move on
          up_if.winc  <= 1'b1;
          up_if.wdata <= data_q[i]; //send the current byte onto the wdata bus
          break;              // Exit the backpressure loop, proceed to next byte
        end
      end
   end

endtask

// ─── drive_nothing ───────────────────────────────────────────────────────────

task asyncf_driver::drive_nothing();
   @(posedge up_if.wclk);              // Wait for a rising clock edge
   if (no_tr) up_if.winc <= 1'b0;     // Only pull winc low when there is no active transaction
                                       // (avoids accidentally clearing winc mid-packet)
endtask

// ─── End of Include Guard ────────────────────────────────────────────────────
`endif

/*

Why virtual interface?

Driver is software (class space) — needs a pointer to the real hardware wires


*/