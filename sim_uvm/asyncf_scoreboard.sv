// Include guard — prevents double compilation
`ifndef ASYNCF_SCOREBOARD__SV
`define ASYNCF_SCOREBOARD__SV

// Scoreboard — compares expected transactions (from model) vs actual (from DUT)
// Receives transactions from two sources and checks they match
class asyncf_scoreboard extends uvm_scoreboard;

   // A queue (dynamic ordered list) to hold expected transactions until the actual ones arrive
   asyncf_transaction  expect_queue[$];

   // Port to receive EXPECTED transactions — fed by the reference model
   uvm_blocking_get_port #(asyncf_transaction)  exp_port;

   // Port to receive ACTUAL transactions — fed by the down-side monitor (what DUT produced)
   uvm_blocking_get_port #(asyncf_transaction)  act_port;

   // Register with UVM factory
   `uvm_component_utils(asyncf_scoreboard)

   // Task/function prototypes — bodies defined outside the class below
   extern function new(string name, uvm_component parent = null);
   extern virtual function void build_phase(uvm_phase phase);
   extern virtual task main_phase(uvm_phase phase);
endclass

// Constructor — standard UVM component constructor
function asyncf_scoreboard::new(string name, uvm_component parent = null);
   super.new(name, parent);
endfunction

// Build phase — create the two get ports before simulation starts
function void asyncf_scoreboard::build_phase(uvm_phase phase);
   super.build_phase(phase);
   exp_port = new("exp_port", this); // Create the expected transaction port
   act_port = new("act_port", this); // Create the actual transaction port
endfunction

// main_phase — runs for the entire simulation
// Two parallel threads: one collects expected, one collects actual and compares
task asyncf_scoreboard::main_phase(uvm_phase phase);
   asyncf_transaction  get_expect,  get_actual, tmp_tran; // local transaction handles
   bit result; // stores pass(1) or fail(0) of comparison

   super.main_phase(phase); // run uvm_scoreboard's main_phase first

   fork
      // Thread 1 — collect EXPECTED transactions and store them in the queue
      while (1) begin
         exp_port.get(get_expect);          // block until a new expected transaction arrives
         expect_queue.push_back(get_expect); // add it to the back of the queue
      end

      // Thread 2 — collect ACTUAL transactions and compare against expected
      while (1) begin
         act_port.get(get_actual); // block until a new actual transaction arrives from DUT

         if(expect_queue.size() > 0) begin  // check if there is an expected transaction waiting
            tmp_tran = expect_queue.pop_front(); // take the oldest expected transaction
            result = get_actual.compare(tmp_tran); // compare actual vs expected (1=match, 0=mismatch)

            if(result) begin
               // Transactions match — test passing
               `uvm_info("asyncf_scoreboard", "Compare SUCCESSFULLY", UVM_LOW);
            end
            else begin
               // Transactions do not match — test failing
               `uvm_error("asyncf_scoreboard", "Compare FAILED");
               $display("the expect pkt is");
               tmp_tran.print();    // print expected transaction fields
               $display("the actual pkt is");
               get_actual.print();  // print actual transaction fields
            end
         end
         else begin
            // DUT produced output but nothing was expected — something is seriously wrong
            `uvm_error("asyncf_scoreboard", "Received from DUT, while Expect Queue is empty");
            $display("the unexpected pkt is");
            get_actual.print(); // print the unexpected transaction
         end
      end
   join
endtask

// End of include guard
`endif
