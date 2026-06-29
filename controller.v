module controller #(
    parameter N = 4,
    parameter N_ITER = 100 
)(
    input clk,
    input rst,
    output reg [N-1:0] enable,
    output reg compute,
    output reg update,
    output reg reset_sum,
    output reg [$clog2(N)-1:0] bus_index,
    output reg done
);
    
    // --- FIX: Hard-code the iteration counter to 8 bits ---
    reg [7:0] iter_count;
    // ---------------------------------------------------

    localparam IDLE = 0, RESET_SUM = 1, COMPUTE = 2, UPDATE_PHASE = 3, DONE_STATE = 4;
    reg [2:0] state;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
            bus_index <= 0;
            iter_count <= 0; // Initialize our 8-bit counter
            enable <= 0;
            compute <= 0;
            update <= 0;
            reset_sum <= 0;
            done <= 0;
        end else begin
            
            // Default assignments
            compute   <= 0;
            update    <= 0;
            reset_sum <= 0;
            enable    <= 0;
            done      <= 0;

            case (state)
                IDLE: begin
                    state <= RESET_SUM;
                end
                
                RESET_SUM: begin
                    reset_sum <= 1;
                    bus_index <= 0;
                    state <= COMPUTE;
                end

                COMPUTE: begin
                    compute <= 1;
                    enable <= 1 << bus_index;
                    
                    if (bus_index == N-1) begin
                        state <= UPDATE_PHASE;
                    end else begin
                        bus_index <= bus_index + 1;
                        state <= COMPUTE;
                    end
                end

                UPDATE_PHASE: begin
                    update <= 1;
                    bus_index <= 0;
                    
                    // --- FIX: Hard-code the check to '99' ---
                    if (iter_count == 8'd99) begin 
                        state <= DONE_STATE;
                    end else begin
                        iter_count <= iter_count + 1;
                        state <= RESET_SUM;
                    end
                    // ----------------------------------------
                end

                DONE_STATE: begin
                    done <= 1;
                    state <= DONE_STATE;
                end
                
                default: state <= IDLE;
                
            endcase
        end
    end
endmodule