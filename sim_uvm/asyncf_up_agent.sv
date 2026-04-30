// Include guard — prevents double compilation
`ifndef ASYNCF_UP_AGENT__SV
`define ASYNCF_UP_AGENT__SV

// Agent — container that groups sequencer, driver and monitor together
// Represents the complete write-side (upstream) verification component
class asyncf_up_agent extends uvm_agent;

   // Handles to the three child components this agent owns
   asyncf_up_sequencer  sqr; // sequencer — sends transactions to the driver
   asyncf_driver        drv; // driver    — drives transactions onto DUT pins
   asyncf_up_monitor    mon; // monitor   — watches DUT pins and reports transactions

   // Analysis port — exposes the monitor's output to the outside world (env/scoreboard)
   // This is just a pointer to mon.ap — not a new port
   uvm_analysis_port #(asyncf_transaction) ap;

   // Constructor — standard UVM component constructor
   function new(string name, uvm_component parent);
      super.new(name, parent);
   endfunction

   // Prototypes — bodies defined outside the class below
   extern virtual function void build_phase(uvm_phase phase);   // create child components
   extern virtual function void connect_phase(uvm_phase phase); // connect ports between children

   // Register with UVM factory
   `uvm_component_utils(asyncf_up_agent)
endclass


// build_phase — create all three child components using the UVM factory
function void asyncf_up_agent::build_phase(uvm_phase phase);
   super.build_phase(phase);
   // type_id::create() is the factory way to create components
   // args: ("instance name", parent component)
   sqr = asyncf_up_sequencer::type_id::create("sqr", this); // create sequencer, parent = this agent
   drv = asyncf_driver::type_id::create("drv", this);       // create driver,     parent = this agent
   mon = asyncf_up_monitor::type_id::create("mon", this);   // create monitor,    parent = this agent
endfunction

// connect_phase — wire up the ports between child components
function void asyncf_up_agent::connect_phase(uvm_phase phase);
   super.connect_phase(phase);
   // Connect driver's pull port to sequencer's export
   // This is how the driver receives transactions from the sequencer
   drv.seq_item_port.connect(sqr.seq_item_export);
   // Expose the monitor's analysis port at the agent level
   // env can now connect to agent.ap instead of agent.mon.ap
   ap = mon.ap;
endfunction

// End of include guard
`endif

