// Behavioural simulation models of the SCL 0.8 um cells used by the Kriya chip top (rtl/chip/kriya_chip.v). PRELIMINARY.
// Function only, written from the pin behaviour (no SCL model or layout data). For gate-level work use the SCL cell models.
module SPAD00 (input PADIN, output OUT1); assign OUT1 = PADIN; endmodule              // input pad
module IPSH00 (input PADIN, output OUT1); assign OUT1 = PADIN; endmodule              // Schmitt input pad
module OTPD02 (input IN1, output PAD); assign PAD = IN1; endmodule                    // output pad
module BPT102 (inout PAD, input CORE, input IO, output CORE1);                        // bidirectional pad: IO is active low
  assign PAD = IO ? 1'bz : CORE; assign CORE1 = PAD; endmodule
module INVR00 (input IN1, output OUT1); assign OUT1 = ~IN1; endmodule                 // inverter (pad enable polarity)
module ASPAD00 (); endmodule                                                          // unused frame placeholder
module PVDD01 (); endmodule
module PVSS01 (); endmodule
