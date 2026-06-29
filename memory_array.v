//
// 4. MEMORY ARRAY (STATE HOLDER)
//
// - FIX: 'rst' logic now initializes theta[] to the
//   project's specification, not just 0.
//
module memory_array #(
    parameter WIDTH = 16,
    parameter N = 4,
    parameter FRAC = 12,
    parameter TWO_PI = 16'd25736,
    parameter PI_5 = 16'd2574 // pi/5 in Q4.12
)(
    input clk,
    input rst,
    input [WIDTH*N-1:0] theta_in, // From CUs (next_thetas)
    input update,
    output [WIDTH*N-1:0] theta_out // To CUs (current_thetas)
);
    reg [WIDTH-1:0] theta [0:N-1];
    integer i;
    
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            // Initialize to (2*pi*i / N) + (pi/5)
            // This is synthesizable initialization
            for (i = 0; i < N; i = i + 1)
                theta[i] <= ((TWO_PI * i) / N) + PI_5;
        end
        else if (update) begin
            // On update pulse, latch all new theta values
            for (i = 0; i < N; i = i + 1)
                theta[i] <= theta_in[WIDTH*i +: WIDTH];
        end
    end

    // Combinational assignment of outputs
    generate
        genvar j;
        for (j = 0; j < N; j = j + 1) begin : out_assign
            assign theta_out[WIDTH*j +: WIDTH] = theta[j];
        end
    endgenerate
endmodule