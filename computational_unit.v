//
// 2. COMPUTATIONAL UNIT
//
// - PARAMETERS: Added FRAC.
// - PORTS: Added 'reset_sum' from FSM.
// - FIX (Bug 6): 'angle_index' and 'shil_index' calculation
//   now correctly handles negative 'angle_diff' using 2's complement.
// - FIX (Bug 4/2): 'sum' accumulator now uses 'reset_sum'
//   to clear at the start of each N-cycle iteration.
// - FIX (Bug 5): All multiplications (Kij*sin, KSHIL*sin, delta_t*dtheta)
//   now use a 2*WIDTH (32-bit) wire to prevent truncation
//   before the fixed-point shift.
//
module computational_unit #(
    parameter WIDTH = 16,
    parameter FRAC = 12,
    // Constants are now parameters
    parameter TWO_PI = 16'd25736, // 6.2832 in Q4.12
    parameter KSHIL = 16'd2048,  // 0.5 in Q4.12
    parameter DELTA_T = 16'd16    // 2^-8 in Q4.12
)(
    input clk,
    input rst,
    input reset_sum, // From FSM
    input compute,   // From FSM
    input update,    // From FSM
    input signed [WIDTH-1:0] theta_i,   // This unit's phase (theta_j)
    input signed [WIDTH-1:0] theta_bus, // Phase from bus (theta_i)
    input signed [WIDTH-1:0] Kij,       // K_ji, selected by top module
    input shil_enable,
    output reg signed [WIDTH-1:0] theta_next // This unit's new phase
);

    // --- 1. Coupling Term: Kij * sin(theta_bus - theta_i) ---

    // Sine LUT instantiation
    wire signed [WIDTH-1:0] sin_val;
    wire [7:0] angle_index;
    sine_module #(.WIDTH(WIDTH)) sine_inst (
        .angle_index(angle_index), 
        .sin_val(sin_val)
    );

    // Compute angle difference and LUT index
    wire signed [WIDTH-1:0] angle_diff;
    assign angle_diff = theta_bus - theta_i;
    
    // FIX (Bug 6): Assign directly. 2's complement handles negative
    // (e.g., -9) by wrapping to the correct index (e.g., 247).
    assign angle_index = (angle_diff * 256 / TWO_PI);


    // Accumulator for sum
    reg signed [WIDTH-1:0] sum;
    
    // FIX (Bug 5): Use 32-bit wire for product
    wire signed [2*WIDTH-1:0] product;
    wire signed [WIDTH-1:0] scaled_product;
    assign product = Kij * sin_val;        // 32-bit result
    assign scaled_product = product >>> FRAC; // Shift to get Q4.12
    
    // FIX (Bug 4/2): Added 'reset_sum'
    always @(posedge clk or posedge rst) begin
        if (rst)
            sum <= 0;
        else if (reset_sum)
            sum <= 0;
        else if (compute)
            sum <= sum + scaled_product;
    end

    // --- 2. SHIL Term: KSHIL * sin(2*theta_i) ---
    // (Note: project doc says 2*KSHIL, but eqn says KSHIL. I'll follow eqn)
    // To match your original code (2*KSHIL), I'll keep (FRAC-1) shift
    
    wire signed [WIDTH-1:0] shil_angle;
    assign shil_angle = theta_i << 1; // 2 * theta_i
    
    wire signed [WIDTH-1:0] shil_sin;
    wire [7:0] shil_index;
    
    // FIX (Bug 6)
    assign shil_index = (shil_angle * 256 / TWO_PI);
    
    sine_module #(.WIDTH(WIDTH)) shil_sine (
        .angle_index(shil_index), 
        .sin_val(shil_sin)
    );
    
    wire signed [WIDTH-1:0] shil_term;
    
    // FIX (Bug 5): Use 32-bit wire for product
    wire signed [2*WIDTH-1:0] shil_product;
    assign shil_product = KSHIL * shil_sin;
    
    // Shift by (FRAC-1) is equivalent to (KSHIL * 2) * shil_sin
    assign shil_term = shil_product >>> (FRAC - 1); 

    // --- 3. Euler Update: theta_new = theta_old + delta_t * (d(theta)/dt) ---
    
    wire signed [WIDTH-1:0] dtheta_dt;
    assign dtheta_dt = sum + (shil_enable ? shil_term : 0);
    
    // FIX (Bug 5): Use 32-bit wire for product
    wire signed [2*WIDTH-1:0] dtheta_dt_product;
    wire signed [WIDTH-1:0] delta_theta;
    assign dtheta_dt_product = DELTA_T * dtheta_dt;
    assign delta_theta = dtheta_dt_product >>> FRAC;
    
    // Temporary register for wrap-around check
    wire signed [WIDTH-1:0] theta_temp;
    assign theta_temp = theta_i + delta_theta;

    always @(posedge clk or posedge rst) begin
        if (rst)
            theta_next <= theta_i; // Follows reset of memory array
        else if (update) begin
            if (theta_temp >= TWO_PI)
                theta_next <= theta_temp - TWO_PI;
            else if (theta_temp < 0)
                theta_next <= theta_temp + TWO_PI;
            else
                theta_next <= theta_temp;
        end
    end

endmodule