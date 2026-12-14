// uart_tx.sv - 8N1 UART transmitter (LSB first), matches uart_rx.sv timing
// Pulse `start` for ONE cycle while `busy` is low; `data` must be valid in that cycle.
module uart_tx #(
    parameter integer clk_freq  = 125_000_000,
    parameter integer baud_rate = 115_200
)(
    input  logic       clk,
    input  logic       reset_n,
    input  logic [7:0] data,
    input  logic       start,
    output logic       tx,
    output logic       busy
);

    localparam integer clk_count = clk_freq / baud_rate;

    typedef enum logic [1:0] {IDLE, START, DATA, STOP} state_t;
    state_t state;

    integer     count;
    logic [2:0] bit_idx;
    logic [7:0] shreg;

    assign busy = (state != IDLE);

    always_ff @(posedge clk) begin
        if (!reset_n) begin
            state   <= IDLE;
            tx      <= 1'b1;
            count   <= 0;
            bit_idx <= 3'd0;
            shreg   <= 8'h00;
        end
        else begin
            case (state)
                IDLE: begin
                    tx      <= 1'b1;
                    count   <= 0;
                    bit_idx <= 3'd0;
                    if (start) begin
                        shreg <= data;
                        tx    <= 1'b0;          // start bit
                        state <= START;
                    end
                end

                START: begin
                    if (count == clk_count - 1) begin
                        count <= 0;
                        tx    <= shreg[0];      // first data bit
                        state <= DATA;
                    end
                    else count <= count + 1;
                end

                DATA: begin
                    if (count == clk_count - 1) begin
                        count <= 0;
                        if (bit_idx == 3'd7) begin
                            tx    <= 1'b1;      // stop bit
                            state <= STOP;
                        end
                        else begin
                            bit_idx <= bit_idx + 1'b1;
                            tx      <= shreg[bit_idx + 1'b1];
                        end
                    end
                    else count <= count + 1;
                end

                STOP: begin
                    if (count == clk_count - 1) begin
                        count <= 0;
                        state <= IDLE;
                    end
                    else count <= count + 1;
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule