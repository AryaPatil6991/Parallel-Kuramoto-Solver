//
// 7. TESTBENCH
//
// - Updated to pass parameters to the UUT.
// - No other changes needed.
//
module testbench;
    parameter N = 4;
    parameter WIDTH = 16;
    parameter FRAC = 12;

    reg clk = 0;
    reg rst = 1;
    wire [WIDTH*N-1:0] theta_out;
    wire done;

    top_module #(
        .N(N), 
        .WIDTH(WIDTH),
        .FRAC(FRAC)
    ) uut (
        .clk(clk), 
        .rst(rst), 
        .theta_out(theta_out), 
        .done(done)
    );

    always #5 clk = ~clk;

    integer i;

    initial begin
        $dumpfile("kuramoto.vcd");
        $dumpvars(0, testbench);
        
        #20 rst = 0; // De-assert reset
        
        wait(done); // Wait for simulation to finish
        
        #20; // Wait a few cycles for signals to settle
        
        $display("Simulation done.");
        $display("Final phases (Q4.12 fixed-point):");
        for (i = 0; i < N; i = i + 1) begin
            $display("theta_out[%0d] = %d", i, $signed(theta_out[WIDTH*i +: WIDTH]));
        end
        $finish;
    end
endmodule