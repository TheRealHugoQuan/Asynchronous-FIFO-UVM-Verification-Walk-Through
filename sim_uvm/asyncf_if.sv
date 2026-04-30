`ifndef ASYNCF_IF__SV
`define ASYNCF_IF__SV

/*

this file is to set up inteface which bundles the wires into single logical plug usb cable
connect from the testbench to the DUT, and from the DUT to the testbench
*/

//handles the write domain
interface up_if(input wclk, input wrst_n);
//the bundle
   logic wcin; //logic will figure out if it is a wire or reg
   logic [7:0] wdata;
   logic wfull;
endinterface

//handles the read domain
interface down_if(input rclk, input rrst_n);
   logic rcin; //logic will figure out if it is a wire or reg
   logic [7:0] rdata;
   logic rempty;
endinterface


`endif //ASYNCF_IF__SV