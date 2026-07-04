`timescale 1ns / 1ps
// ============================================================
// tb_ascon_mode_flow.v
//
// ModelSim functional verification with readable mode-by-mode flow.
// It prints:
//   1) AEAD128 ENC input -> ciphertext/tag
//   2) AEAD128 DEC ciphertext/tag -> recovered plaintext
//   3) Compare recovered plaintext with original plaintext
//   4) Wrong-tag rejection
//   5) HASH256 input -> digest
//   6) XOF128 input -> 64-byte output
//
// DUT: ascon_top
// Waveform: tb_ascon_mode_flow.vcd
// ============================================================
module tb_ascon_mode_flow;

    localparam integer MAX_BYTES = 64;

    reg clk;
    reg rst_n;
    reg start;
    reg [1:0] mode;

    reg [127:0] key;
    reg [127:0] nonce;
    reg [7:0] ad_len;
    reg [7:0] data_len;
    reg [7:0] xof_out_len;
    reg [8*MAX_BYTES-1:0] ad_in;
    reg [8*MAX_BYTES-1:0] data_in;
    reg [127:0] tag_in;

    wire [8*MAX_BYTES-1:0] data_out;
    wire [255:0] hash_out;
    wire [8*MAX_BYTES-1:0] xof_out;
    wire [127:0] tag_out;
    wire busy;
    wire done;
    wire tag_ok;
    wire error;

    reg [8*MAX_BYTES-1:0] original_plaintext;
    reg [8*MAX_BYTES-1:0] enc_ciphertext;
    reg [127:0] enc_tag;
    reg [8*MAX_BYTES-1:0] dec_plaintext;

    integer pass_count;
    integer fail_count;

    ascon_top #(
        .MAX_BYTES(MAX_BYTES)
    ) dut (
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

    initial begin
        clk = 1'b0;
        forever #10 clk = ~clk; // 50 MHz
    end

    task print_line;
        begin
            $display("----------------------------------------------------------------");
        end
    endtask

    task print_bytes;
        input [8*MAX_BYTES-1:0] vec;
        input integer n;
        integer i;
        begin
            if (n == 0) begin
                $write("<empty>");
            end else begin
                for (i = 0; i < n; i = i + 1) begin
                    $write("%02x", vec[8*i +: 8]);
                    if ((i % 16) == 15 && (i != n-1)) begin
                        $write("\n        ");
                    end
                end
            end
            $write("\n");
        end
    endtask

    task check_result;
        input condition;
        input [8*160-1:0] name;
        begin
            if (condition) begin
                pass_count = pass_count + 1;
                $display("[PASS] %0s", name);
            end else begin
                fail_count = fail_count + 1;
                $display("[FAIL] %0s", name);
            end
        end
    endtask

    task reset_dut;
        begin
            rst_n = 1'b0;
            start = 1'b0;
            mode = 2'd0;
            key = 128'd0;
            nonce = 128'd0;
            ad_len = 8'd0;
            data_len = 8'd0;
            xof_out_len = 8'd0;
            ad_in = {8*MAX_BYTES{1'b0}};
            data_in = {8*MAX_BYTES{1'b0}};
            tag_in = 128'd0;
            repeat (5) @(posedge clk);
            rst_n = 1'b1;
            repeat (5) @(posedge clk);
        end
    endtask

    task run_core;
        begin
            @(posedge clk);
            start = 1'b1;
            @(posedge clk);
            start = 1'b0;
            wait (done == 1'b1);
            @(posedge clk);
        end
    endtask

    task load_ad_17;
        begin
            ad_len = 8'd17;
            ad_in = {8*MAX_BYTES{1'b0}};
            ad_in[8*0  +: 8] = 8'ha0;
            ad_in[8*1  +: 8] = 8'ha1;
            ad_in[8*2  +: 8] = 8'ha2;
            ad_in[8*3  +: 8] = 8'ha3;
            ad_in[8*4  +: 8] = 8'ha4;
            ad_in[8*5  +: 8] = 8'ha5;
            ad_in[8*6  +: 8] = 8'ha6;
            ad_in[8*7  +: 8] = 8'ha7;
            ad_in[8*8  +: 8] = 8'ha8;
            ad_in[8*9  +: 8] = 8'ha9;
            ad_in[8*10 +: 8] = 8'haa;
            ad_in[8*11 +: 8] = 8'hab;
            ad_in[8*12 +: 8] = 8'hac;
            ad_in[8*13 +: 8] = 8'had;
            ad_in[8*14 +: 8] = 8'hae;
            ad_in[8*15 +: 8] = 8'haf;
            ad_in[8*16 +: 8] = 8'hb0;
        end
    endtask

    task load_plaintext_31;
        integer i;
        begin
            data_len = 8'd31;
            data_in = {8*MAX_BYTES{1'b0}};
            for (i = 0; i < 31; i = i + 1) begin
                data_in[8*i +: 8] = 8'h30 + i[7:0];
            end
            original_plaintext = data_in;
        end
    endtask

    task load_msg_19;
        integer i;
        begin
            data_len = 8'd19;
            data_in = {8*MAX_BYTES{1'b0}};
            for (i = 0; i < 19; i = i + 1) begin
                data_in[8*i +: 8] = 8'hc0 + i[7:0];
            end
        end
    endtask

    initial begin
        $dumpfile("tb_ascon_mode_flow.vcd");
        $dumpvars(0, tb_ascon_mode_flow);

        pass_count = 0;
        fail_count = 0;
        original_plaintext = {8*MAX_BYTES{1'b0}};
        enc_ciphertext = {8*MAX_BYTES{1'b0}};
        enc_tag = 128'd0;
        dec_plaintext = {8*MAX_BYTES{1'b0}};

        reset_dut();

        print_line();
        $display("ASCON MODE FLOW TESTBENCH - MODELSIM FUNCTIONAL VERIFICATION");
        $display("DUT: ascon_top");
        $display("Mode 00 = AEAD128 ENC");
        $display("Mode 01 = AEAD128 DEC");
        $display("Mode 10 = HASH256");
        $display("Mode 11 = XOF128");
        print_line();

        key   = 128'h0f0e0d0c0b0a09080706050403020100;
        nonce = 128'h1f1e1d1c1b1a19181716151413121110;
        load_ad_17();
        load_plaintext_31();

        // ========================================================
        // FLOW 1: AEAD ENCRYPT
        // ========================================================
        print_line();
        $display("[FLOW 1] AEAD128 ENCRYPT");
        $display("Mode      : 00");
        $display("Key       : %032x", key);
        $display("Nonce     : %032x", nonce);
        $write  ("AD input  : "); print_bytes(ad_in, ad_len);
        $write  ("PT input  : "); print_bytes(data_in, data_len);
        $display("Operation : plaintext + AD -> ciphertext + tag");

        mode = 2'b00;
        tag_in = 128'd0;
        xof_out_len = 8'd0;
        run_core();

        enc_ciphertext = data_out;
        enc_tag = tag_out;

        $write  ("CT output : "); print_bytes(enc_ciphertext, data_len);
        $display("TAG output: %032x", enc_tag);
        check_result((!error && tag_ok), "AEAD encrypt finished with tag_ok=1 and error=0");

        // ========================================================
        // FLOW 2: AEAD DECRYPT
        // ========================================================
        print_line();
        $display("[FLOW 2] AEAD128 DECRYPT");
        $display("Mode      : 01");
        $write  ("CT input  : "); print_bytes(enc_ciphertext, data_len);
        $display("TAG input : %032x", enc_tag);
        $display("Operation : ciphertext + tag + AD -> recovered plaintext");

        mode = 2'b01;
        data_in = enc_ciphertext;
        tag_in = enc_tag;
        run_core();

        dec_plaintext = data_out;

        $write  ("PT output : "); print_bytes(dec_plaintext, data_len);
        check_result((!error && tag_ok), "AEAD decrypt accepted correct tag");
        check_result((dec_plaintext[8*31-1:0] == original_plaintext[8*31-1:0]),
                     "Recovered plaintext equals original plaintext");

        // ========================================================
        // FLOW 3: WRONG-TAG REJECTION
        // ========================================================
        print_line();
        $display("[FLOW 3] AEAD128 WRONG-TAG REJECTION");
        $display("Mode      : 01");
        $write  ("CT input  : "); print_bytes(enc_ciphertext, data_len);
        $display("TAG input : %032x  <-- bit[0] flipped", enc_tag ^ 128'h1);
        $display("Operation : ciphertext + wrong tag -> authentication reject");

        mode = 2'b01;
        data_in = enc_ciphertext;
        tag_in = enc_tag ^ 128'h1;
        run_core();

        $display("tag_ok    : %0d", tag_ok);
        check_result((!error && !tag_ok), "Wrong tag was rejected");

        // ========================================================
        // FLOW 4: HASH256
        // ========================================================
        print_line();
        $display("[FLOW 4] ASCON-HASH256");
        $display("Mode      : 10");
        $display("Operation : message -> 256-bit digest");

        mode = 2'b10;
        ad_len = 8'd0;
        xof_out_len = 8'd0;
        tag_in = 128'd0;
        load_msg_19();

        $write("MSG input : "); print_bytes(data_in, data_len);
        run_core();

        $display("Digest    : %064x", hash_out);
        check_result((!error && (hash_out == 256'hc2bce02ff066e35148d3fb7640465b641fa0099c1ccb2e9f8f98eb65f813a2f0)),
                     "Hash256 digest matches reference");

        // ========================================================
        // FLOW 5: XOF128
        // ========================================================
        print_line();
        $display("[FLOW 5] ASCON-XOF128");
        $display("Mode      : 11");
        $display("Operation : message -> 64-byte extendable output");

        mode = 2'b11;
        ad_len = 8'd0;
        xof_out_len = 8'd64;
        tag_in = 128'd0;
        load_msg_19();

        $write("MSG input : "); print_bytes(data_in, data_len);
        run_core();

        $write("XOF output: "); print_bytes(xof_out, 64);
        check_result((!error && (xof_out[511:0] ==
                     512'ha8533f60d13cdd515b54d9c98be21e248b75a77deb0f2fd763f2bea4b08aefd76ff07587ae797a076eb0aad271deea6fd74c25c8bd71f0f9c01782486e95ec15)),
                     "XOF128 64-byte output matches reference");

        print_line();
        $display("============================== SUMMARY ==============================");
        $display("TOTAL CHECKS = %0d", pass_count + fail_count);
        $display("PASS         = %0d", pass_count);
        $display("FAIL         = %0d", fail_count);
        if (fail_count == 0) begin
            $display("FINAL RESULT : PASS - MODE FLOW VERIFIED");
        end else begin
            $display("FINAL RESULT : FAIL - CHECK FLOW ABOVE");
        end
        print_line();

        #1000;
        $finish;
    end

endmodule
