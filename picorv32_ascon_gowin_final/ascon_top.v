`timescale 1ns / 1ps
// ============================================================
// ascon_top.v
// Single-file synthesizable ASCON RTL for FPGA / PicoRV32 MMIO integration.
//
// Contains:
//   1) ascon_round
//   2) ascon_core_full      // internal buffered ASCON core
//   3) ascon_top            // integration wrapper used by this SoC project
//
// Main module for PicoRV32/MMIO integration:
//   ascon_top
//
// Supported modes:
//   mode 2'b00: Ascon-AEAD128 encrypt
//   mode 2'b01: Ascon-AEAD128 decrypt + tag_ok
//   mode 2'b10: Ascon-Hash256
//   mode 2'b11: Ascon-XOF128
//
// Notes:
//   - Functional implementation, one ASCON round per clock.
//   - Side-channel masking is not included.
//   - Byte 0 is stored in bits [7:0] of packed vectors.
// ============================================================

// ============================================================
// ASCON permutation round, NIST SP 800-232 compatible round layer
// Word convention: little-endian bytes inside each 64-bit word,
// same as ascon-c LOADBYTES/STOREBYTES.
// ============================================================
module ascon_round (
    input  wire [63:0] x0_i,
    input  wire [63:0] x1_i,
    input  wire [63:0] x2_i,
    input  wire [63:0] x3_i,
    input  wire [63:0] x4_i,
    input  wire [7:0]  rc_i,
    output wire [63:0] x0_o,
    output wire [63:0] x1_o,
    output wire [63:0] x2_o,
    output wire [63:0] x3_o,
    output wire [63:0] x4_o
);

    function [63:0] rotr;
        input [63:0] x;
        input integer n;
        begin
            rotr = (x >> n) | (x << (64-n));
        end
    endfunction

    wire [63:0] c0, c1, c2, c3, c4;
    wire [63:0] t0, t1, t2, t3, t4;
    wire [63:0] p0, p1, p2, p3, p4;

    // 1. Add round constant to x2, low byte, as in reference implementation.
    assign c0 = x0_i;
    assign c1 = x1_i;
    assign c2 = x2_i ^ {56'd0, rc_i};
    assign c3 = x3_i;
    assign c4 = x4_i;

    // 2. Substitution layer.
    wire [63:0] s0 = c0 ^ c4;
    wire [63:0] s4 = c4 ^ c3;
    wire [63:0] s2 = c2 ^ c1;
    wire [63:0] s1 = c1;
    wire [63:0] s3 = c3;

    assign t0 = s0 ^ ((~s1) & s2);
    assign t1 = s1 ^ ((~s2) & s3);
    assign t2 = s2 ^ ((~s3) & s4);
    assign t3 = s3 ^ ((~s4) & s0);
    assign t4 = s4 ^ ((~s0) & s1);

    assign p1 = t1 ^ t0;
    assign p0 = t0 ^ t4;
    assign p3 = t3 ^ t2;
    assign p2 = ~t2;
    assign p4 = t4;

    // 3. Linear diffusion layer.
    assign x0_o = p0 ^ rotr(p0, 19) ^ rotr(p0, 28);
    assign x1_o = p1 ^ rotr(p1, 61) ^ rotr(p1, 39);
    assign x2_o = p2 ^ rotr(p2,  1) ^ rotr(p2,  6);
    assign x3_o = p3 ^ rotr(p3, 10) ^ rotr(p3, 17);
    assign x4_o = p4 ^ rotr(p4,  7) ^ rotr(p4, 41);

endmodule


// ============================================================
// ascon_core_full.v
// Buffered ASCON core for FPGA / PicoRV32 MMIO / UART verification.
//
// Implements the NIST SP 800-232 style algorithms used by ascon-c:
//   mode 0: Ascon-AEAD128 encrypt, rate 16 bytes, p12/p8
//   mode 1: Ascon-AEAD128 decrypt + tag check, rate 16 bytes, p12/p8
//   mode 2: Ascon-Hash256, rate 8 bytes, p12
//   mode 3: Ascon-XOF128, rate 8 bytes, p12, output up to MAX_BYTES
//
// Byte order convention for all packed vectors:
//   byte 0 is bits [7:0], byte 1 is bits [15:8], ...
// This matches ascon-c LOADBYTES/STOREBYTES little-endian byte packing.
//
// Notes:
//   - This is a clean, synthesizable, one-round-per-clock core.
//   - Side-channel masking is NOT implemented.
//   - MAX_BYTES defaults to 128 for AD, message/ciphertext, and XOF output.
// ============================================================
module ascon_core_full #(
    parameter integer MAX_BYTES = 128
)(
    input  wire                     clk,
    input  wire                     rst_n,
    input  wire                     start,
    input  wire [1:0]               mode,

    input  wire [127:0]             key,
    input  wire [127:0]             nonce,

    input  wire [7:0]               ad_len,
    input  wire [7:0]               data_len,
    input  wire [7:0]               xof_out_len,

    input  wire [8*MAX_BYTES-1:0]   ad_in,
    input  wire [8*MAX_BYTES-1:0]   data_in,
    input  wire [127:0]             tag_in,

    output reg  [8*MAX_BYTES-1:0]   data_out,
    output reg  [255:0]             hash_out,
    output reg  [8*MAX_BYTES-1:0]   xof_out,
    output reg  [127:0]             tag_out,

    output reg                      busy,
    output reg                      done,
    output reg                      tag_ok,
    output reg                      error
);

    localparam [1:0] MODE_AEAD_ENC = 2'd0;
    localparam [1:0] MODE_AEAD_DEC = 2'd1;
    localparam [1:0] MODE_HASH256  = 2'd2;
    localparam [1:0] MODE_XOF128   = 2'd3;

    // ascon-c constants.h formulas evaluated as 64-bit little-endian words.
    localparam [63:0] ASCON_128A_IV = 64'h00001000808c0001; // variant=1, a=12, b=8, tag=128, rate=16
    localparam [63:0] ASCON_HASH_IV = 64'h0000080100cc0002; // variant=2, a=12, b=12, hash=256, rate=8
    localparam [63:0] ASCON_XOF_IV  = 64'h0000080000cc0003; // variant=3, a=12, b=12, rate=8

    localparam [63:0] PAD0 = 64'h0000000000000001;      // PAD(0)
    localparam [63:0] DSEP = 64'h8000000000000000;      // SETBYTE(0x80, 7)

    localparam ST_IDLE             = 6'd0;
    localparam ST_PERM             = 6'd1;
    localparam ST_AEAD_INIT_DONE   = 6'd2;
    localparam ST_AEAD_AD          = 6'd3;
    localparam ST_AEAD_DOMAIN      = 6'd4;
    localparam ST_AEAD_MSG         = 6'd5;
    localparam ST_AEAD_FINAL       = 6'd6;
    localparam ST_HASH_INIT_DONE   = 6'd7;
    localparam ST_HASH_ABSORB      = 6'd8;
    localparam ST_HASH_SQUEEZE     = 6'd9;
    localparam ST_DONE             = 6'd10;

    reg [5:0] state;
    reg [5:0] ret_state;

    reg [63:0] x0, x1, x2, x3, x4;
    wire [63:0] rx0, rx1, rx2, rx3, rx4;

    reg [3:0] round_cnt;
    reg [3:0] perm_rounds;
    wire [3:0] round_index;
    wire [7:0] round_const;

    reg [1:0]  mode_r;
    reg [127:0] key_r, nonce_r, tag_in_r;
    reg [7:0] ad_len_r, data_len_r, xof_len_r;
    reg [8*MAX_BYTES-1:0] ad_buf, data_buf;

    reg [7:0] offset;
    reg [7:0] rem;
    reg [7:0] out_offset;
    reg [7:0] out_rem;

    wire [63:0] K0 = key_r[63:0];
    wire [63:0] K1 = key_r[127:64];
    wire [63:0] N0 = nonce_r[63:0];
    wire [63:0] N1 = nonce_r[127:64];

    assign round_index = 4'd12 - perm_rounds + round_cnt;

    function [7:0] rc_by_index;
        input [3:0] idx;
        begin
            case (idx)
                4'd0:  rc_by_index = 8'hf0;
                4'd1:  rc_by_index = 8'he1;
                4'd2:  rc_by_index = 8'hd2;
                4'd3:  rc_by_index = 8'hc3;
                4'd4:  rc_by_index = 8'hb4;
                4'd5:  rc_by_index = 8'ha5;
                4'd6:  rc_by_index = 8'h96;
                4'd7:  rc_by_index = 8'h87;
                4'd8:  rc_by_index = 8'h78;
                4'd9:  rc_by_index = 8'h69;
                4'd10: rc_by_index = 8'h5a;
                default: rc_by_index = 8'h4b;
            endcase
        end
    endfunction
    assign round_const = rc_by_index(round_index);

    ascon_round u_round (
        .x0_i(x0), .x1_i(x1), .x2_i(x2), .x3_i(x3), .x4_i(x4),
        .rc_i(round_const),
        .x0_o(rx0), .x1_o(rx1), .x2_o(rx2), .x3_o(rx3), .x4_o(rx4)
    );

    function [63:0] load64;
        input [8*MAX_BYTES-1:0] vec;
        input integer off;
        input integer n;
        integer j;
        reg [63:0] tmp;
        begin
            tmp = 64'd0;
            for (j = 0; j < 8; j = j + 1) begin
                if (j < n) begin
                    tmp[8*j +: 8] = vec[8*(off+j) +: 8];
                end
            end
            load64 = tmp;
        end
    endfunction

    function [63:0] clearbytes;
        input [63:0] word;
        input integer n;
        integer j;
        reg [63:0] tmp;
        begin
            tmp = word;
            for (j = 0; j < 8; j = j + 1) begin
                if (j < n) tmp[8*j +: 8] = 8'd0;
            end
            clearbytes = tmp;
        end
    endfunction

    function [63:0] pad_word;
        input integer n;
        begin
            pad_word = 64'd0;
            case (n)
                0: pad_word = 64'h0000000000000001;
                1: pad_word = 64'h0000000000000100;
                2: pad_word = 64'h0000000000010000;
                3: pad_word = 64'h0000000001000000;
                4: pad_word = 64'h0000000100000000;
                5: pad_word = 64'h0000010000000000;
                6: pad_word = 64'h0001000000000000;
                default: pad_word = 64'h0100000000000000;
            endcase
        end
    endfunction

    function [8*MAX_BYTES-1:0] store64_vec;
        input [8*MAX_BYTES-1:0] vec;
        input integer off;
        input [63:0] word;
        input integer n;
        integer j;
        reg [8*MAX_BYTES-1:0] tmp;
        begin
            tmp = vec;
            for (j = 0; j < 8; j = j + 1) begin
                if (j < n) tmp[8*(off+j) +: 8] = word[8*j +: 8];
            end
            store64_vec = tmp;
        end
    endfunction

    function [255:0] store64_hash;
        input [255:0] vec;
        input integer off;
        input [63:0] word;
        input integer n;
        integer j;
        reg [255:0] tmp;
        begin
            tmp = vec;
            for (j = 0; j < 8; j = j + 1) begin
                if (j < n) tmp[8*(off+j) +: 8] = word[8*j +: 8];
            end
            store64_hash = tmp;
        end
    endfunction

    task start_perm;
        input [3:0] rounds;
        input [5:0] return_state;
        begin
            perm_rounds <= rounds;
            round_cnt   <= 4'd0;
            ret_state   <= return_state;
            state       <= ST_PERM;
        end
    endtask

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= ST_IDLE;
            busy       <= 1'b0;
            done       <= 1'b0;
            tag_ok     <= 1'b0;
            error      <= 1'b0;
            data_out   <= {8*MAX_BYTES{1'b0}};
            hash_out   <= 256'd0;
            xof_out    <= {8*MAX_BYTES{1'b0}};
            tag_out    <= 128'd0;
            x0 <= 64'd0; x1 <= 64'd0; x2 <= 64'd0; x3 <= 64'd0; x4 <= 64'd0;
            round_cnt <= 4'd0;
            perm_rounds <= 4'd0;
            ret_state <= ST_IDLE;
            offset <= 8'd0;
            rem <= 8'd0;
            out_offset <= 8'd0;
            out_rem <= 8'd0;
            mode_r <= 2'd0;
            key_r <= 128'd0;
            nonce_r <= 128'd0;
            tag_in_r <= 128'd0;
            ad_len_r <= 8'd0;
            data_len_r <= 8'd0;
            xof_len_r <= 8'd0;
            ad_buf <= {8*MAX_BYTES{1'b0}};
            data_buf <= {8*MAX_BYTES{1'b0}};
        end else begin
            done <= 1'b0;

            case (state)
                ST_IDLE: begin
                    busy <= 1'b0;
                    if (start) begin
                        busy   <= 1'b1;
                        error  <= 1'b0;
                        tag_ok <= 1'b0;
                        data_out <= {8*MAX_BYTES{1'b0}};
                        hash_out <= 256'd0;
                        xof_out  <= {8*MAX_BYTES{1'b0}};
                        tag_out  <= 128'd0;

                        mode_r     <= mode;
                        key_r      <= key;
                        nonce_r    <= nonce;
                        tag_in_r   <= tag_in;
                        ad_len_r   <= ad_len;
                        data_len_r <= data_len;
                        xof_len_r  <= xof_out_len;
                        ad_buf     <= ad_in;
                        data_buf   <= data_in;

                        if ((ad_len > MAX_BYTES) || (data_len > MAX_BYTES) || (xof_out_len > MAX_BYTES)) begin
                            error <= 1'b1;
                            state <= ST_DONE;
                        end else if ((mode == MODE_AEAD_ENC) || (mode == MODE_AEAD_DEC)) begin
                            x0 <= ASCON_128A_IV;
                            x1 <= key[63:0];
                            x2 <= key[127:64];
                            x3 <= nonce[63:0];
                            x4 <= nonce[127:64];
                            start_perm(4'd12, ST_AEAD_INIT_DONE);
                        end else begin
                            x0 <= (mode == MODE_HASH256) ? ASCON_HASH_IV : ASCON_XOF_IV;
                            x1 <= 64'd0;
                            x2 <= 64'd0;
                            x3 <= 64'd0;
                            x4 <= 64'd0;
                            start_perm(4'd12, ST_HASH_INIT_DONE);
                        end
                    end
                end

                ST_PERM: begin
                    x0 <= rx0;
                    x1 <= rx1;
                    x2 <= rx2;
                    x3 <= rx3;
                    x4 <= rx4;
                    if (round_cnt == perm_rounds - 1'b1) begin
                        round_cnt <= 4'd0;
                        state <= ret_state;
                    end else begin
                        round_cnt <= round_cnt + 1'b1;
                    end
                end

                ST_AEAD_INIT_DONE: begin
                    x3 <= x3 ^ K0;
                    x4 <= x4 ^ K1;
                    offset <= 8'd0;
                    rem <= ad_len_r;
                    state <= ST_AEAD_AD;
                end

                ST_AEAD_AD: begin
                    if (rem >= 8'd16) begin
                        x0 <= x0 ^ load64(ad_buf, offset, 8);
                        x1 <= x1 ^ load64(ad_buf, offset + 8, 8);
                        offset <= offset + 8'd16;
                        rem <= rem - 8'd16;
                        start_perm(4'd8, ST_AEAD_AD);
                    end else if (ad_len_r != 8'd0) begin
                        if (rem >= 8'd8) begin
                            x0 <= x0 ^ load64(ad_buf, offset, 8);
                            x1 <= x1 ^ load64(ad_buf, offset + 8, rem - 8) ^ pad_word(rem - 8);
                        end else begin
                            x0 <= x0 ^ load64(ad_buf, offset, rem) ^ pad_word(rem);
                        end
                        start_perm(4'd8, ST_AEAD_DOMAIN);
                    end else begin
                        state <= ST_AEAD_DOMAIN;
                    end
                end

                ST_AEAD_DOMAIN: begin
                    x4 <= x4 ^ DSEP;
                    offset <= 8'd0;
                    rem <= data_len_r;
                    state <= ST_AEAD_MSG;
                end

                ST_AEAD_MSG: begin
                    if (rem >= 8'd16) begin
                        if (mode_r == MODE_AEAD_ENC) begin
                            x0 <= x0 ^ load64(data_buf, offset, 8);
                            x1 <= x1 ^ load64(data_buf, offset + 8, 8);
                            data_out <= store64_vec(store64_vec(data_out, offset, x0 ^ load64(data_buf, offset, 8), 8),
                                                     offset + 8, x1 ^ load64(data_buf, offset + 8, 8), 8);
                        end else begin
                            data_out <= store64_vec(store64_vec(data_out, offset, x0 ^ load64(data_buf, offset, 8), 8),
                                                     offset + 8, x1 ^ load64(data_buf, offset + 8, 8), 8);
                            x0 <= load64(data_buf, offset, 8);
                            x1 <= load64(data_buf, offset + 8, 8);
                        end
                        offset <= offset + 8'd16;
                        rem <= rem - 8'd16;
                        start_perm(4'd8, ST_AEAD_MSG);
                    end else begin
                        if (mode_r == MODE_AEAD_ENC) begin
                            if (rem >= 8'd8) begin
                                x0 <= x0 ^ load64(data_buf, offset, 8);
                                x1 <= x1 ^ load64(data_buf, offset + 8, rem - 8) ^ pad_word(rem - 8);
                                data_out <= store64_vec(store64_vec(data_out, offset, x0 ^ load64(data_buf, offset, 8), 8),
                                                         offset + 8, x1 ^ load64(data_buf, offset + 8, rem - 8), rem - 8);
                            end else begin
                                x0 <= x0 ^ load64(data_buf, offset, rem) ^ pad_word(rem);
                                data_out <= store64_vec(data_out, offset, x0 ^ load64(data_buf, offset, rem), rem);
                            end
                        end else begin
                            if (rem >= 8'd8) begin
                                data_out <= store64_vec(store64_vec(data_out, offset, x0 ^ load64(data_buf, offset, 8), 8),
                                                         offset + 8, x1 ^ load64(data_buf, offset + 8, rem - 8), rem - 8);
                                x0 <= load64(data_buf, offset, 8);
                                x1 <= (clearbytes(x1, rem - 8) | load64(data_buf, offset + 8, rem - 8)) ^ pad_word(rem - 8);
                            end else begin
                                data_out <= store64_vec(data_out, offset, x0 ^ load64(data_buf, offset, rem), rem);
                                x0 <= (clearbytes(x0, rem) | load64(data_buf, offset, rem)) ^ pad_word(rem);
                            end
                        end
                        x2 <= x2 ^ K0;
                        x3 <= x3 ^ K1;
                        start_perm(4'd12, ST_AEAD_FINAL);
                    end
                end

                ST_AEAD_FINAL: begin
                    x3 <= x3 ^ K0;
                    x4 <= x4 ^ K1;
                    tag_out <= {x4 ^ K1, x3 ^ K0}; // packed bytes: low 64 bits are x3 bytes, high 64 bits are x4 bytes
                    if (mode_r == MODE_AEAD_DEC) begin
                        tag_ok <= ({x4 ^ K1, x3 ^ K0} == tag_in_r);
                    end else begin
                        tag_ok <= 1'b1;
                    end
                    state <= ST_DONE;
                end

                ST_HASH_INIT_DONE: begin
                    offset <= 8'd0;
                    rem <= data_len_r;
                    state <= ST_HASH_ABSORB;
                end

                ST_HASH_ABSORB: begin
                    if (rem >= 8'd8) begin
                        x0 <= x0 ^ load64(data_buf, offset, 8);
                        offset <= offset + 8'd8;
                        rem <= rem - 8'd8;
                        start_perm(4'd12, ST_HASH_ABSORB);
                    end else begin
                        x0 <= x0 ^ load64(data_buf, offset, rem) ^ pad_word(rem);
                        out_offset <= 8'd0;
                        out_rem <= (mode_r == MODE_HASH256) ? 8'd32 : xof_len_r;
                        start_perm(4'd12, ST_HASH_SQUEEZE);
                    end
                end

                ST_HASH_SQUEEZE: begin
                    if (out_rem == 8'd0) begin
                        state <= ST_DONE;
                    end else begin
                        if (mode_r == MODE_HASH256) begin
                            hash_out <= store64_hash(hash_out, out_offset, x0, (out_rem > 8'd8) ? 8 : out_rem);
                        end else begin
                            xof_out <= store64_vec(xof_out, out_offset, x0, (out_rem > 8'd8) ? 8 : out_rem);
                        end
                        if (out_rem > 8'd8) begin
                            out_offset <= out_offset + 8'd8;
                            out_rem <= out_rem - 8'd8;
                            start_perm(4'd12, ST_HASH_SQUEEZE);
                        end else begin
                            out_rem <= 8'd0;
                            state <= ST_DONE;
                        end
                    end
                end

                ST_DONE: begin
                    busy <= 1'b0;
                    done <= 1'b1;
                    state <= ST_IDLE;
                end

                default: begin
                    state <= ST_IDLE;
                    busy <= 1'b0;
                    error <= 1'b1;
                end
            endcase
        end
    end

endmodule


// ============================================================
// Integration wrapper for projects/PD/SoC flows that expect a
// top-level core module named "ascon_top".
// This wrapper maps directly to the internal ascon_core_full.
// ============================================================
module ascon_top #(
    parameter integer MAX_BYTES = 128
)(
    input  wire                     clk,
    input  wire                     rst_n,
    input  wire                     start,
    input  wire [1:0]               mode,

    input  wire [127:0]             key,
    input  wire [127:0]             nonce,

    input  wire [7:0]               ad_len,
    input  wire [7:0]               data_len,
    input  wire [7:0]               xof_out_len,

    input  wire [8*MAX_BYTES-1:0]   ad_in,
    input  wire [8*MAX_BYTES-1:0]   data_in,
    input  wire [127:0]             tag_in,

    output wire [8*MAX_BYTES-1:0]   data_out,
    output wire [255:0]             hash_out,
    output wire [8*MAX_BYTES-1:0]   xof_out,
    output wire [127:0]             tag_out,

    output wire                     busy,
    output wire                     done,
    output wire                     tag_ok,
    output wire                     error
);

    ascon_core_full #(
        .MAX_BYTES(MAX_BYTES)
    ) u_ascon_core_full (
        .clk(clk),
        .rst_n(rst_n),
        .start(start),
        .mode(mode),
        .key(key),
        .nonce(nonce),
        .ad_len(ad_len),
        .data_len(data_len),
        .xof_out_len(xof_out_len),
        .ad_in(ad_in),
        .data_in(data_in),
        .tag_in(tag_in),
        .data_out(data_out),
        .hash_out(hash_out),
        .xof_out(xof_out),
        .tag_out(tag_out),
        .busy(busy),
        .done(done),
        .tag_ok(tag_ok),
        .error(error)
    );

endmodule
