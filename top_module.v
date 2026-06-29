//
// 6. TOP MODULE (Corrected)
//
// - FIX (Error 10170): Changed all module instantiations to
//   use positional parameter assignments instead of named (.param)
//   assignments. This is more compatible with Verilog-2001.
//
// - FIX (Bug 3 / Synthesis): Replaced the 2D 'K_MATRIX'
//   (which is a SystemVerilog feature) with a 'case' statement
//   inside the generate loop. This is standard Verilog-2001
//   and will synthesize correctly.
//
module top_module #(
    parameter N = 4, 
    parameter WIDTH = 16,
    parameter FRAC = 12
)(
    input clk,
    input rst,
    output [WIDTH*N-1:0] theta_out,
    output done
);

    // --- Define Fixed-Point Constants ---
    localparam TWO_PI = 16'd25736;
    localparam PI_5 = 16'd2574;
    localparam K_VAL = 16'd2048;   // 0.5
    localparam KSHIL_VAL = 16'd2048;   // 0.5
    localparam DELTA_T_VAL = 16'd16;      // 2^-8
    
    // --- Wires ---
    wire [N-1:0] enable;
    wire compute, update, reset_sum;
    wire [$clog2(N)-1:0] bus_index; // This is 'i'
    wire [WIDTH-1:0] bus_out;

    wire [WIDTH*N-1:0] current_thetas; // From memory
    wire [WIDTH*N-1:0] next_thetas;    // From CUs

    // --- Controller FSM ---
    // Using positional parameters: (N, N_ITER)
    controller #(
        N, 
        100
    ) ctrl (
        .clk(clk), .rst(rst), 
        .enable(enable), .compute(compute), .update(update), 
        .reset_sum(reset_sum), .bus_index(bus_index), .done(done)
    );

    // --- Shared Bus ---
    // Using positional parameters: (WIDTH, N)
    shared_bus #(
        WIDTH, 
        N
    ) bus (
        .theta(current_thetas), 
        .enable(enable), .bus_out(bus_out)
    );

    // --- Memory Array (State) ---
    // Using positional parameters: (WIDTH, N, FRAC, TWO_PI, PI_5)
    memory_array #(
        WIDTH, 
        N, 
        FRAC, 
        TWO_PI, 
        PI_5
    ) mem (
        .clk(clk), .rst(rst), 
        .theta_in(next_thetas), 
        .update(update), 
        .theta_out(current_thetas)
    );

    // Final output is the settled state from memory
    assign theta_out = current_thetas;

    // --- Generate N Computational Units ---
    genvar j; // 'j' is the index of the CU
    generate
        for (j = 0; j < N; j = j + 1) begin : units
            
            // FIX (Bug 3 / Synthesis): Define K_ji for CU 'j'
            // This replaces the 2D K_MATRIX.
            // You MUST edit this logic to match your Erdos-Renyi graph.
            // This example is for N=4 with one edge (1, 2).
            reg [WIDTH-1:0] Kij_to_use;
            always @(*) begin
                case (j) // 'j' is this CU's index
                    0: // Logic for CU 0
                        case (bus_index) // 'i'
                            default: Kij_to_use = 0;
                        endcase
                    1: // Logic for CU 1
                        case (bus_index) // 'i'
                            2: Kij_to_use = K_VAL; // K_1,2
                            default: Kij_to_use = 0;
                        endcase
                    2: // Logic for CU 2
                        case (bus_index) // 'i'
                            1: Kij_to_use = K_VAL; // K_2,1
                            default: Kij_to_use = 0;
                        endcase
                    3: // Logic for CU 3
                        case (bus_index) // 'i'
                            default: Kij_to_use = 0;
                        endcase
                    default: Kij_to_use = 0;
                endcase
            end
        
            // Using positional parameters:
            // (WIDTH, FRAC, TWO_PI, KSHIL_VAL, DELTA_T_VAL)
            computational_unit #(
                WIDTH,
                FRAC,
                TWO_PI,
                KSHIL_VAL,
                DELTA_T_VAL
            ) cu_inst (
                .clk(clk), .rst(rst),
                .reset_sum(reset_sum),
                .compute(compute), 
                .update(update),
                .theta_i(current_thetas[WIDTH*j +: WIDTH]), // theta_j
                .theta_bus(bus_out),                         // theta_i
                .Kij(Kij_to_use),                            // K_ji
                .shil_enable(1'b1), 
                .theta_next(next_thetas[WIDTH*j +: WIDTH])
            );
        end
    endgenerate

endmodule