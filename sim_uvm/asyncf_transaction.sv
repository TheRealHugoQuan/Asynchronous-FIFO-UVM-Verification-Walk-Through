/*

in the transaction files, we In UVM, we don't think about "setting winc to 1 and wdata to 8'hFF" individually.
We package everything into a "Data Object" called a Transaction.

*/


`ifndef ASYNCF_TRANSACTION__SV
`define ASYNCF_TRANSACTION__SV

/*

Everything you want to send through a UVM sequencer and driver must inherit from uvm_sequence_item.
 This gives your transaction "UVM powers," like the ability to be generated in a sequence and timed correctly to the driver.
 pack_bytes() / compare() / print() utilities

*/
/*
Instead of wiggling individual signals, you package everything into one object:
//extends uvm sequence item to get UVM powers
can be sent through the sequencer and driver, and can be printed and compared

*/
class asyncf_transaction extends uvm_sequence_item; //will create object from this later

rand bit[7:0] data; //rand generates random data between 0 to 255


/*
   helper tools for printing transactions
*/
`uvm_object_utils_begin(asyncf_transaction)
   `uvm_field_int(data, UVM_ALL_ON)
`uvm_object_utils_end

/*
   Standard SystemVerilog class stuff. Every UVM object needs a new function to exist in memory. super.new() calls the constructor of the base UVM class to make sure all the underlying UVM machinery is initialized.
*/
function new(string name = "asyncf_transaction");
   super.new(name); //calls the conrtcutor of the base class (uvm_sequence_item) to make sure all the underlying UVM machinery is initialized.
endfunction

endclass
`endif
