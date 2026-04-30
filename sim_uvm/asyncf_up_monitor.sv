// Include guard — prevents this file being compiled twice
`ifndef ASYNCF_UP_MONITOR__SV
`define ASYNCF_UP_MONITOR__SV

// Monitor class — passively watches the write-side interface (up_if)
// Never drives any signals — only reads/samples them
class asyncf_up_monitor extends uvm_monitor;

   // Virtual interface handle — pointer to the actual DUT write-side wires
   virtual up_if up_if;

   // Analysis port — the output channel of the monitor
   // Sends observed transactions to the scoreboard (and any other subscribers)
   /*

   Monitor observes signal
   → packages into transaction
      → broadcasts via ap.write()
         → scoreboard receives it
         → coverage collector receives it   (if connected)
         → logger receives it               (if connected)


   */
   uvm_analysis_port #(asyncf_transaction)  ap; //monitor is able to have multiple subscribers

   // Register this class with the UVM factory
   `uvm_component_utils(asyncf_up_monitor)

   // Constructor — standard UVM monitor class constructor
   function new(string name = "asyncf_up_monitor", uvm_component parent = null);
      super.new(name, parent); // Initialize parent class (uvm_monitor) with name and parent
   endfunction

   // Build phase — runs before simulation, used to get interface and create the analysis port
   virtual function void build_phase(uvm_phase phase);
      super.build_phase(phase); // Run uvm_monitor's build_phase first
      // Get the virtual interface from the UVM config DB — fatal if not found
      if(!uvm_config_db#(virtual up_if)::get(this, "", "up_if", up_if))
         `uvm_fatal("asyncf_up_mornitor", "virtual interface must be set for up_if!!!")
      // Create the analysis port — must be done here before simulation starts
      ap = new("ap", this);
   endfunction

   // Task prototypes — bodies defined outside the class below
   extern task main_phase(uvm_phase phase);           // Forever loop: collect and broadcast transactions
   extern task collect_one_pkt(asyncf_transaction tr); // Wait for one valid write and capture it
endclass

// main_phase — runs for the entire simulation
// Continuously collects packets and broadcasts them via the analysis port
task asyncf_up_monitor::main_phase(uvm_phase phase);
   asyncf_transaction tr; // Local handle to hold each new transaction
   while(1) begin
      tr = new("tr");        // Create a fresh empty transaction object each iteration
      collect_one_pkt(tr);   // Wait until a valid write happens, then fill tr with the data from the driver
      ap.write(tr);          // Broadcast the captured transaction to all subscribers (scoreboard)
   end
endtask

// collect_one_pkt — waits for a valid write on the interface and captures the data
task asyncf_up_monitor::collect_one_pkt(asyncf_transaction tr);

   // Wait until winc goes high — that signals a valid write is happening
   while(1) begin
      @(posedge up_if.wclk); // Wait for a rising clock edge
      if(up_if.winc) break;  // If write-increment is high, a write is happening — exit loop
   end

   // Log the start of packet collection (UVM_MEDIUM = medium verbosity level)
   `uvm_info("asyncf_up_monitor", "begin to collect one pkt", UVM_MEDIUM);
   // Capture the data from the interface into the transaction object
   tr.data = up_if.wdata;
   // Wait one more clock — ensures the transaction is fully complete before reporting
   @(posedge up_if.wclk);
   // Log the end of packet collection
   `uvm_info("asyncf_up_monitor", "end collect one pkt", UVM_MEDIUM);
endtask


// End of include guard
`endif
