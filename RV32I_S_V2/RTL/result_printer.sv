// result_printer.sv - prints "R=XXXXXXXX\r\n" (value in hex) every PERIOD_CLKS clocks.
// Repeating means Arduino Serial Monitor shows the value no matter when you open it
// (opening it can reset an Arduino/ESP bridge, which would otherwise lose a one-shot line).
module result_printer #(
    parameter integer clk_freq   = 125_000_000,
    parameter integer baud_rate  = 115_200,
    parameter integer PERIOD_CLKS = 62_500_000      // ~0.5 s at 125 MHz
)(
    input  logic        clk,
    input  logic        reset_n,
    input  logic [31:0] value,
    output logic        tx
);

    logic [7:0] tx_data;
    logic       tx_start, tx_busy;

    uart_tx #(.clk_freq(clk_freq), .baud_rate(baud_rate)) u_tx (
        .clk(clk), .reset_n(reset_n), .data(tx_data), .start(tx_start),
        .tx(tx), .busy(tx_busy)
    );

    typedef enum logic [1:0] {WAIT, ISSUE, PULSE, DONE} state_t;
    state_t state;

    integer      timer;
    logic [31:0] snap;
    logic [3:0]  idx;                   // 0..11

    function automatic logic [7:0] hexch(input logic [3:0] n);
        hexch = (n < 4'd10) ? (8'h30 + {4'b0, n}) : (8'h41 + {4'b0, n} - 8'd10);
    endfunction

    // 0:'R' 1:'=' 2..9: eight hex digits (MSB first) 10:CR 11:LF
    function automatic logic [7:0] char_at(input logic [3:0] i, input logic [31:0] v);
        case (i)
            4'd0:    char_at = "R";
            4'd1:    char_at = "=";
            4'd10:   char_at = 8'h0D;
            4'd11:   char_at = 8'h0A;
            default: char_at = hexch(v[(4'd9 - i) * 4 +: 4]);
        endcase
    endfunction

    always_ff @(posedge clk) begin
        if (!reset_n) begin
            state    <= WAIT;
            timer    <= 0;
            snap     <= 32'b0;
            idx      <= 4'd0;
            tx_data  <= 8'h00;
            tx_start <= 1'b0;
        end
        else begin
            tx_start <= 1'b0;
            case (state)
                WAIT: begin
                    if (timer == PERIOD_CLKS - 1) begin
                        timer <= 0;
                        snap  <= value;         // one stable snapshot per line
                        idx   <= 4'd0;
                        state <= ISSUE;
                    end
                    else timer <= timer + 1;
                end

                ISSUE: if (!tx_busy) begin
                    tx_data  <= char_at(idx, snap);
                    tx_start <= 1'b1;           // visible to uart_tx next cycle
                    state    <= PULSE;
                end

                PULSE: state <= DONE;           // start was high for exactly one cycle

                DONE: if (!tx_busy) begin
                    if (idx == 4'd11) state <= WAIT;
                    else begin
                        idx   <= idx + 1'b1;
                        state <= ISSUE;
                    end
                end
            endcase
        end
    end

endmodule