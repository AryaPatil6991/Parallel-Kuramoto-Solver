
module shared_bus #(
    parameter WIDTH = 16, 
    parameter N = 4
)(
    input [WIDTH*N-1:0] theta,
    input [N-1:0] enable, // Only one high at a time
    output reg [WIDTH-1:0] bus_out
);
    integer i;
    always @(*) begin
        bus_out = {WIDTH{1'bz}};
        for (i = 0; i < N; i = i + 1)
            if (enable[i])
                bus_out = theta[WIDTH*i +: WIDTH];
    end
endmodule