`timescale 1ns/1ps
// ============================================================
// ascon_mmio.v
// Memory-mapped wrapper for the buffered `ascon_top` core.
// Target: PicoRV32 native memory bus / Gowin FPGA project.
//
// IMPORTANT BYTE ORDER:
//   The ASCON core stores byte 0 in bits [7:0]. This wrapper maps
//   PicoRV32 little-endian 32-bit MMIO writes directly into that format:
//      wdata[7:0]   -> byte[offset + 0]
//      wdata[15:8]  -> byte[offset + 1]
//      wdata[23:16] -> byte[offset + 2]
//      wdata[31:24] -> byte[offset + 3]
//
// Register map, relative to ASCON_BASE = 0x2000_4000:
//   0x000 CTRL       W: bit0=start, bit1=clear_done
//   0x004 STATUS     R: bit0=busy, bit1=done, bit2=tag_ok, bit3=error
//   0x008 MODE       RW: 0=enc, 1=dec, 2=hash256, 3=xof128
//   0x00C AD_LEN     RW: associated-data length in bytes, max MAX_BYTES
//   0x010 DATA_LEN   RW: plaintext/ciphertext/message length in bytes
//   0x014 XOF_LEN    RW: XOF output length in bytes, max MAX_BYTES
//   0x020..0x02F KEY       RW 128-bit, byte-addressed
//   0x030..0x03F NONCE     RW 128-bit, byte-addressed
//   0x040..0x04F TAG_IN    RW 128-bit, byte-addressed
//   0x050..0x05F TAG_OUT   R  128-bit, byte-addressed
//   0x100..0x17F AD_BUF    RW up to MAX_BYTES bytes
//   0x200..0x27F DATA_IN   RW up to MAX_BYTES bytes
//   0x300..0x37F DATA_OUT  R  up to MAX_BYTES bytes
//   0x400..0x41F HASH_OUT  R  32 bytes
//   0x500..0x57F XOF_OUT   R  up to MAX_BYTES bytes
// ============================================================
module ascon_mmio #(
    parameter integer MAX_BYTES = 128
)(
    input  wire        clk,
    input  wire        core_clk,   // reserved; use clk for first integration to avoid CDC issues
    input  wire        resetn,
    input  wire        valid,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    input  wire [3:0]  wstrb,
    output wire        ready,
    output reg  [31:0] rdata
);

    // MMIO offsets
    localparam [11:0] OFF_CTRL     = 12'h000;
    localparam [11:0] OFF_STATUS   = 12'h004;
    localparam [11:0] OFF_MODE     = 12'h008;
    localparam [11:0] OFF_AD_LEN   = 12'h00C;
    localparam [11:0] OFF_DATA_LEN = 12'h010;
    localparam [11:0] OFF_XOF_LEN  = 12'h014;
    localparam [11:0] OFF_KEY      = 12'h020;
    localparam [11:0] OFF_NONCE    = 12'h030;
    localparam [11:0] OFF_TAG_IN   = 12'h040;
    localparam [11:0] OFF_TAG_OUT  = 12'h050;
    localparam [11:0] OFF_AD_BUF   = 12'h100;
    localparam [11:0] OFF_DATA_IN  = 12'h200;
    localparam [11:0] OFF_DATA_OUT = 12'h300;
    localparam [11:0] OFF_HASH_OUT = 12'h400;
    localparam [11:0] OFF_XOF_OUT  = 12'h500;

    wire [11:0] off   = addr[11:0];
    wire        wr_en = valid && (|wstrb);
    wire        rd_en = valid && !(|wstrb);

    // This peripheral responds immediately to a PicoRV32 bus request.
    assign ready = valid;

    reg [1:0]   mode_reg;
    reg [7:0]   ad_len_reg;
    reg [7:0]   data_len_reg;
    reg [7:0]   xof_len_reg;

    reg [127:0] key_reg;
    reg [127:0] nonce_reg;
    reg [127:0] tag_in_reg;

    reg [8*MAX_BYTES-1:0] ad_buf_reg;
    reg [8*MAX_BYTES-1:0] data_in_reg;

    reg [8*MAX_BYTES-1:0] data_out_latched;
    reg [255:0]           hash_out_latched;
    reg [8*MAX_BYTES-1:0] xof_out_latched;
    reg [127:0]           tag_out_latched;

    reg done_sticky;
    reg tag_ok_sticky;
    reg error_sticky;
    reg core_start;

    wire [8*MAX_BYTES-1:0] core_data_out;
    wire [255:0]           core_hash_out;
    wire [8*MAX_BYTES-1:0] core_xof_out;
    wire [127:0]           core_tag_out;
    wire                   core_busy;
    wire                   core_done;
    wire                   core_tag_ok;
    wire                   core_error;

    // First integration uses one clock domain. Keep core_clk as a port for future CMU experiments.
    wire unused_core_clk = core_clk;

    ascon_top #(
        .MAX_BYTES(MAX_BYTES)
    ) u_ascon_top (
        .clk(clk),
        .rst_n(resetn),
        .start(core_start),
        .mode(mode_reg),
        .key(key_reg),
        .nonce(nonce_reg),
        .ad_len(ad_len_reg),
        .data_len(data_len_reg),
        .xof_out_len(xof_len_reg),
        .ad_in(ad_buf_reg),
        .data_in(data_in_reg),
        .tag_in(tag_in_reg),
        .data_out(core_data_out),
        .hash_out(core_hash_out),
        .xof_out(core_xof_out),
        .tag_out(core_tag_out),
        .busy(core_busy),
        .done(core_done),
        .tag_ok(core_tag_ok),
        .error(core_error)
    );

    function [127:0] write_bytes128;
        input [127:0] oldv;
        input [11:0]  req_off;
        input [31:0]  wd;
        input [3:0]   be;
        input integer base;
        integer k;
        integer idx;
        reg [127:0] tmp;
        begin
            tmp = oldv;
            for (k = 0; k < 4; k = k + 1) begin
                idx = req_off - base + k;
                if (be[k] && idx >= 0 && idx < 16)
                    tmp[8*idx +: 8] = wd[8*k +: 8];
            end
            write_bytes128 = tmp;
        end
    endfunction

    function [8*MAX_BYTES-1:0] write_bytes_max;
        input [8*MAX_BYTES-1:0] oldv;
        input [11:0]  req_off;
        input [31:0]  wd;
        input [3:0]   be;
        input integer base;
        integer k;
        integer idx;
        reg [8*MAX_BYTES-1:0] tmp;
        begin
            tmp = oldv;
            for (k = 0; k < 4; k = k + 1) begin
                idx = req_off - base + k;
                if (be[k] && idx >= 0 && idx < MAX_BYTES)
                    tmp[8*idx +: 8] = wd[8*k +: 8];
            end
            write_bytes_max = tmp;
        end
    endfunction

    function [31:0] read_bytes128;
        input [127:0] vec;
        input [11:0]  req_off;
        input integer base;
        integer k;
        integer idx;
        reg [31:0] tmp;
        begin
            tmp = 32'h0000_0000;
            for (k = 0; k < 4; k = k + 1) begin
                idx = req_off - base + k;
                if (idx >= 0 && idx < 16)
                    tmp[8*k +: 8] = vec[8*idx +: 8];
            end
            read_bytes128 = tmp;
        end
    endfunction

    function [31:0] read_bytes256;
        input [255:0] vec;
        input [11:0]  req_off;
        input integer base;
        integer k;
        integer idx;
        reg [31:0] tmp;
        begin
            tmp = 32'h0000_0000;
            for (k = 0; k < 4; k = k + 1) begin
                idx = req_off - base + k;
                if (idx >= 0 && idx < 32)
                    tmp[8*k +: 8] = vec[8*idx +: 8];
            end
            read_bytes256 = tmp;
        end
    endfunction

    function [31:0] read_bytes_max;
        input [8*MAX_BYTES-1:0] vec;
        input [11:0]  req_off;
        input integer base;
        integer k;
        integer idx;
        reg [31:0] tmp;
        begin
            tmp = 32'h0000_0000;
            for (k = 0; k < 4; k = k + 1) begin
                idx = req_off - base + k;
                if (idx >= 0 && idx < MAX_BYTES)
                    tmp[8*k +: 8] = vec[8*idx +: 8];
            end
            read_bytes_max = tmp;
        end
    endfunction

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            mode_reg          <= 2'd0;
            ad_len_reg        <= 8'd0;
            data_len_reg      <= 8'd0;
            xof_len_reg       <= 8'd0;
            key_reg           <= 128'd0;
            nonce_reg         <= 128'd0;
            tag_in_reg        <= 128'd0;
            ad_buf_reg        <= {8*MAX_BYTES{1'b0}};
            data_in_reg       <= {8*MAX_BYTES{1'b0}};
            data_out_latched  <= {8*MAX_BYTES{1'b0}};
            hash_out_latched  <= 256'd0;
            xof_out_latched   <= {8*MAX_BYTES{1'b0}};
            tag_out_latched   <= 128'd0;
            done_sticky       <= 1'b0;
            tag_ok_sticky     <= 1'b0;
            error_sticky      <= 1'b0;
            core_start        <= 1'b0;
        end else begin
            core_start <= 1'b0;

            // Capture final result. Because core_done is registered in the core,
            // the wrapper sees it one clock later with stable result outputs.
            if (core_done) begin
                done_sticky      <= 1'b1;
                tag_ok_sticky    <= core_tag_ok;
                error_sticky     <= core_error;
                data_out_latched <= core_data_out;
                hash_out_latched <= core_hash_out;
                xof_out_latched  <= core_xof_out;
                tag_out_latched  <= core_tag_out;
            end

            if (wr_en) begin
                case (off)
                    OFF_CTRL: begin
                        if (wstrb[0]) begin
                            if (wdata[1]) begin
                                done_sticky   <= 1'b0;
                                tag_ok_sticky <= 1'b0;
                                error_sticky  <= 1'b0;
                            end
                            if (wdata[0] && !core_busy) begin
                                done_sticky   <= 1'b0;
                                tag_ok_sticky <= 1'b0;
                                error_sticky  <= 1'b0;
                                core_start    <= 1'b1;
                            end
                        end
                    end
                    OFF_MODE:     if (wstrb[0]) mode_reg     <= wdata[1:0];
                    OFF_AD_LEN:   if (wstrb[0]) ad_len_reg   <= wdata[7:0];
                    OFF_DATA_LEN: if (wstrb[0]) data_len_reg <= wdata[7:0];
                    OFF_XOF_LEN:  if (wstrb[0]) xof_len_reg  <= wdata[7:0];
                    default: begin
                        if (off >= OFF_KEY      && off < OFF_KEY      + 12'd16)  key_reg     <= write_bytes128(key_reg,      off, wdata, wstrb, OFF_KEY);
                        if (off >= OFF_NONCE    && off < OFF_NONCE    + 12'd16)  nonce_reg   <= write_bytes128(nonce_reg,    off, wdata, wstrb, OFF_NONCE);
                        if (off >= OFF_TAG_IN   && off < OFF_TAG_IN   + 12'd16)  tag_in_reg  <= write_bytes128(tag_in_reg,   off, wdata, wstrb, OFF_TAG_IN);
                        if (off >= OFF_AD_BUF   && off < OFF_AD_BUF   + MAX_BYTES) ad_buf_reg  <= write_bytes_max(ad_buf_reg,   off, wdata, wstrb, OFF_AD_BUF);
                        if (off >= OFF_DATA_IN  && off < OFF_DATA_IN  + MAX_BYTES) data_in_reg <= write_bytes_max(data_in_reg, off, wdata, wstrb, OFF_DATA_IN);
                    end
                endcase
            end
        end
    end

    always @(*) begin
        rdata = 32'h0000_0000;
        if (rd_en) begin
            case (off)
                OFF_CTRL:     rdata = 32'h0000_0000;
                OFF_STATUS:   rdata = {28'd0, error_sticky, tag_ok_sticky, done_sticky, core_busy};
                OFF_MODE:     rdata = {30'd0, mode_reg};
                OFF_AD_LEN:   rdata = {24'd0, ad_len_reg};
                OFF_DATA_LEN: rdata = {24'd0, data_len_reg};
                OFF_XOF_LEN:  rdata = {24'd0, xof_len_reg};
                default: begin
                    if (off >= OFF_KEY      && off < OFF_KEY      + 12'd16)  rdata = read_bytes128(key_reg,          off, OFF_KEY);
                    else if (off >= OFF_NONCE    && off < OFF_NONCE    + 12'd16)  rdata = read_bytes128(nonce_reg,        off, OFF_NONCE);
                    else if (off >= OFF_TAG_IN   && off < OFF_TAG_IN   + 12'd16)  rdata = read_bytes128(tag_in_reg,       off, OFF_TAG_IN);
                    else if (off >= OFF_TAG_OUT  && off < OFF_TAG_OUT  + 12'd16)  rdata = read_bytes128(tag_out_latched,  off, OFF_TAG_OUT);
                    else if (off >= OFF_AD_BUF   && off < OFF_AD_BUF   + MAX_BYTES) rdata = read_bytes_max(ad_buf_reg,      off, OFF_AD_BUF);
                    else if (off >= OFF_DATA_IN  && off < OFF_DATA_IN  + MAX_BYTES) rdata = read_bytes_max(data_in_reg,    off, OFF_DATA_IN);
                    else if (off >= OFF_DATA_OUT && off < OFF_DATA_OUT + MAX_BYTES) rdata = read_bytes_max(data_out_latched, off, OFF_DATA_OUT);
                    else if (off >= OFF_HASH_OUT && off < OFF_HASH_OUT + 12'd32)  rdata = read_bytes256(hash_out_latched, off, OFF_HASH_OUT);
                    else if (off >= OFF_XOF_OUT  && off < OFF_XOF_OUT  + MAX_BYTES) rdata = read_bytes_max(xof_out_latched, off, OFF_XOF_OUT);
                end
            endcase
        end
    end

endmodule
