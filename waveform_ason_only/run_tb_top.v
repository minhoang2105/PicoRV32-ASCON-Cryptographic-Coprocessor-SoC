`timescale 1ns / 1ps
// ============================================================
// run_tb_top.v
// Altera/Intel DE2 top WITHOUT UART.
//
// Purpose:
//   - Synthesize a small-pin board top.
//   - Run the same 20-case ASCON self-test in hardware.
//   - Report status by LEDs.
//   - ModelSim testbench can read internal result_valid/result_pass
//     signals and print a Transcript log.
//
// Required RTL:
//   - ascon_top.v
//
// Quartus top-level entity:
//   run_tb_top
// ============================================================
module run_tb_top (
    input  wire        CLOCK_50,
    input  wire [3:0]  KEY,
    output wire [7:0]  LEDG,
    output wire [17:0] LEDR
);
    localparam integer MAX_BYTES   = 64;
    localparam integer TOTAL_TESTS = 20;

    wire clk_50m = CLOCK_50;
    wire rst_n   = KEY[0];

    reg                      core_start;
    reg [1:0]                mode;
    reg [127:0]              key;
    reg [127:0]              nonce;
    reg [7:0]                ad_len;
    reg [7:0]                data_len;
    reg [7:0]                xof_out_len;
    reg [8*MAX_BYTES-1:0]    ad_in;
    reg [8*MAX_BYTES-1:0]    data_in;
    reg [127:0]              tag_in;

    wire [8*MAX_BYTES-1:0]   data_out;
    wire [255:0]             hash_out;
    wire [8*MAX_BYTES-1:0]   xof_out;
    wire [127:0]             tag_out;
    wire                     core_busy;
    wire                     core_done;
    wire                     tag_ok;
    wire                     core_error;

    ascon_top #(.MAX_BYTES(MAX_BYTES)) u_ascon (
        .clk(clk_50m),
        .rst_n(rst_n),
        .start(core_start),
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
        .busy(core_busy),
        .done(core_done),
        .tag_ok(tag_ok),
        .error(core_error)
    );

    localparam [127:0] KEY_VEC         = 128'h0f0e0d0c0b0a09080706050403020100;
    localparam [127:0] NONCE_VEC       = 128'h1f1e1d1c1b1a19181716151413121110;
    localparam [127:0] NONCE_WRONG_VEC = 128'h1f1e1d1c1b1a19181716151413121111;
    localparam [8*MAX_BYTES-1:0] AD_VEC  = 512'hdfdedddcdbdad9d8d7d6d5d4d3d2d1d0cfcecdcccbcac9c8c7c6c5c4c3c2c1c0bfbebdbcbbbab9b8b7b6b5b4b3b2b1b0afaeadacabaaa9a8a7a6a5a4a3a2a1a0;
    localparam [8*MAX_BYTES-1:0] PT_VEC  = 512'h6f6e6d6c6b6a696867666564636261605f5e5d5c5b5a595857565554535251504f4e4d4c4b4a494847464544434241403f3e3d3c3b3a39383736353433323130;
    localparam [8*MAX_BYTES-1:0] MSG_VEC = 512'hfffefdfcfbfaf9f8f7f6f5f4f3f2f1f0efeeedecebeae9e8e7e6e5e4e3e2e1e0dfdedddcdbdad9d8d7d6d5d4d3d2d1d0cfcecdcccbcac9c8c7c6c5c4c3c2c1c0;

    localparam [2:0] CK_AEAD_ENC = 3'd0;
    localparam [2:0] CK_AEAD_DEC = 3'd1;
    localparam [2:0] CK_REJECT   = 3'd2;
    localparam [2:0] CK_HASH     = 3'd3;
    localparam [2:0] CK_XOF      = 3'd4;

    reg [2:0]              check_kind;
    reg [7:0]              expected_len;
    reg [8*MAX_BYTES-1:0]  expected_data;
    reg [127:0]            expected_tag;
    reg [255:0]            expected_hash;
    reg [8*MAX_BYTES-1:0]  expected_xof;

    reg [5:0] state;
    reg [4:0] test_idx;
    reg [7:0] pass_count;
    reg [7:0] fail_count;
    reg       pass_now;
    reg       done_all;
    reg [24:0] heartbeat;

    // These registers are intentionally left visible for ModelSim testbench logging.
    reg       result_valid;
    reg       result_pass;
    reg [4:0] result_test_id;

    localparam [5:0] ST_IDLE  = 6'd0;
    localparam [5:0] ST_SETUP = 6'd1;
    localparam [5:0] ST_START = 6'd2;
    localparam [5:0] ST_WAIT  = 6'd3;
    localparam [5:0] ST_CHECK = 6'd4;
    localparam [5:0] ST_NEXT  = 6'd5;
    localparam [5:0] ST_END   = 6'd6;

    function prefix_equal;
        input [8*MAX_BYTES-1:0] a;
        input [8*MAX_BYTES-1:0] b;
        input [7:0] n;
        integer i;
        reg ok;
        begin
            ok = 1'b1;
            for (i = 0; i < MAX_BYTES; i = i + 1) begin
                if (i < n) begin
                    if (a[8*i +: 8] !== b[8*i +: 8]) ok = 1'b0;
                end
            end
            prefix_equal = ok;
        end
    endfunction

    always @(posedge clk_50m or negedge rst_n) begin
        if (!rst_n) begin
            state <= ST_IDLE;
            test_idx <= 5'd0;
            pass_count <= 8'd0;
            fail_count <= 8'd0;
            pass_now <= 1'b0;
            done_all <= 1'b0;
            result_valid <= 1'b0;
            result_pass <= 1'b0;
            result_test_id <= 5'd0;
            heartbeat <= 25'd0;

            core_start <= 1'b0;
            mode <= 2'd0;
            key <= 128'd0;
            nonce <= 128'd0;
            ad_len <= 8'd0;
            data_len <= 8'd0;
            xof_out_len <= 8'd0;
            ad_in <= {8*MAX_BYTES{1'b0}};
            data_in <= {8*MAX_BYTES{1'b0}};
            tag_in <= 128'd0;

            check_kind <= CK_AEAD_ENC;
            expected_len <= 8'd0;
            expected_data <= {8*MAX_BYTES{1'b0}};
            expected_tag <= 128'd0;
            expected_hash <= 256'd0;
            expected_xof <= {8*MAX_BYTES{1'b0}};
        end else begin
            heartbeat <= heartbeat + 1'b1;
            core_start <= 1'b0;
            result_valid <= 1'b0;

            case (state)
                ST_IDLE: begin
                    test_idx <= 5'd0;
                    pass_count <= 8'd0;
                    fail_count <= 8'd0;
                    done_all <= 1'b0;
                    state <= ST_SETUP;
                end

                ST_SETUP: begin
                    key <= KEY_VEC;
                    nonce <= NONCE_VEC;
                    ad_in <= AD_VEC;
                    data_in <= {8*MAX_BYTES{1'b0}};
                    tag_in <= 128'd0;
                    xof_out_len <= 8'd0;
                    expected_len <= 8'd0;
                    expected_data <= {8*MAX_BYTES{1'b0}};
                    expected_tag <= 128'd0;
                    expected_hash <= 256'd0;
                    expected_xof <= {8*MAX_BYTES{1'b0}};

                    case (test_idx)
                        5'd0: begin
                            mode <= 2'd0;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd0;
                            data_len <= 8'd0;
                            xof_out_len <= 8'd0;
                            data_in <= PT_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_AEAD_ENC;
                            expected_len <= 8'd0;
                            expected_data <= 512'h00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000;
                            expected_tag <= 128'hc62e8bee468ff66b31c9be1182279c4f;
                        end
                        5'd1: begin
                            mode <= 2'd1;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd0;
                            data_len <= 8'd0;
                            xof_out_len <= 8'd0;
                            data_in <= 512'h00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000;
                            tag_in <= 128'hc62e8bee468ff66b31c9be1182279c4f;
                            check_kind <= CK_AEAD_DEC;
                            expected_len <= 8'd0;
                            expected_data <= PT_VEC;
                            expected_tag <= 128'hc62e8bee468ff66b31c9be1182279c4f;
                        end
                        5'd2: begin
                            mode <= 2'd0;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd0;
                            data_len <= 8'd1;
                            xof_out_len <= 8'd0;
                            data_in <= PT_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_AEAD_ENC;
                            expected_len <= 8'd1;
                            expected_data <= 512'h000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000f8;
                            expected_tag <= 128'hc93b529b55bb573a7584df77cb5ee358;
                        end
                        5'd3: begin
                            mode <= 2'd1;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd0;
                            data_len <= 8'd1;
                            xof_out_len <= 8'd0;
                            data_in <= 512'h000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000f8;
                            tag_in <= 128'hc93b529b55bb573a7584df77cb5ee358;
                            check_kind <= CK_AEAD_DEC;
                            expected_len <= 8'd1;
                            expected_data <= PT_VEC;
                            expected_tag <= 128'hc93b529b55bb573a7584df77cb5ee358;
                        end
                        5'd4: begin
                            mode <= 2'd0;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd1;
                            data_len <= 8'd15;
                            xof_out_len <= 8'd0;
                            data_in <= PT_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_AEAD_ENC;
                            expected_len <= 8'd15;
                            expected_data <= 512'h00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000f522b44f2c81ac67a7939aaebae24e;
                            expected_tag <= 128'h0c1c42fa8fde404dc96ec8f4c66725ff;
                        end
                        5'd5: begin
                            mode <= 2'd1;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd1;
                            data_len <= 8'd15;
                            xof_out_len <= 8'd0;
                            data_in <= 512'h00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000f522b44f2c81ac67a7939aaebae24e;
                            tag_in <= 128'h0c1c42fa8fde404dc96ec8f4c66725ff;
                            check_kind <= CK_AEAD_DEC;
                            expected_len <= 8'd15;
                            expected_data <= PT_VEC;
                            expected_tag <= 128'h0c1c42fa8fde404dc96ec8f4c66725ff;
                        end
                        5'd6: begin
                            mode <= 2'd0;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd16;
                            data_len <= 8'd16;
                            xof_out_len <= 8'd0;
                            data_in <= PT_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_AEAD_ENC;
                            expected_len <= 8'd16;
                            expected_data <= 512'h000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000983e1d3a21b0fa992dc0d88c1ee0ef8c;
                            expected_tag <= 128'h787cfe345696ee38776e1ebe8a5e1e83;
                        end
                        5'd7: begin
                            mode <= 2'd1;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd16;
                            data_len <= 8'd16;
                            xof_out_len <= 8'd0;
                            data_in <= 512'h000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000983e1d3a21b0fa992dc0d88c1ee0ef8c;
                            tag_in <= 128'h787cfe345696ee38776e1ebe8a5e1e83;
                            check_kind <= CK_AEAD_DEC;
                            expected_len <= 8'd16;
                            expected_data <= PT_VEC;
                            expected_tag <= 128'h787cfe345696ee38776e1ebe8a5e1e83;
                        end
                        5'd8: begin
                            mode <= 2'd0;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd17;
                            data_len <= 8'd31;
                            xof_out_len <= 8'd0;
                            data_in <= PT_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_AEAD_ENC;
                            expected_len <= 8'd31;
                            expected_data <= 512'h0000000000000000000000000000000000000000000000000000000000000000000349217a27a54d826d41417778d6d85d285ce471c5018a74ac84775a5a0d02;
                            expected_tag <= 128'h54bb623f9b22c73053fbfd315c8d511b;
                        end
                        5'd9: begin
                            mode <= 2'd1;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd17;
                            data_len <= 8'd31;
                            xof_out_len <= 8'd0;
                            data_in <= 512'h0000000000000000000000000000000000000000000000000000000000000000000349217a27a54d826d41417778d6d85d285ce471c5018a74ac84775a5a0d02;
                            tag_in <= 128'h54bb623f9b22c73053fbfd315c8d511b;
                            check_kind <= CK_AEAD_DEC;
                            expected_len <= 8'd31;
                            expected_data <= PT_VEC;
                            expected_tag <= 128'h54bb623f9b22c73053fbfd315c8d511b;
                        end
                        5'd10: begin
                            mode <= 2'd1;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd17;
                            data_len <= 8'd31;
                            xof_out_len <= 8'd0;
                            data_in <= 512'h0000000000000000000000000000000000000000000000000000000000000000000349217a27a54d826d41417778d6d85d285ce471c5018a74ac84775a5a0d02;
                            tag_in <= (128'h54bb623f9b22c73053fbfd315c8d511b ^ 128'h1);
                            check_kind <= CK_REJECT;
                            expected_len <= 8'd31;
                            expected_data <= PT_VEC;
                            expected_tag <= 128'h54bb623f9b22c73053fbfd315c8d511b;
                        end
                        5'd11: begin
                            mode <= 2'd1;
                            nonce <= NONCE_VEC;
                            ad_len <= 8'd17;
                            data_len <= 8'd31;
                            xof_out_len <= 8'd0;
                            data_in <= 512'h0000000000000000000000000000000000000000000000000000000000000000000349217a27a54d826d41417778d6d85d285ce471c5018a74ac84775a5a0d03;
                            tag_in <= 128'h54bb623f9b22c73053fbfd315c8d511b;
                            check_kind <= CK_REJECT;
                            expected_len <= 8'd31;
                            expected_data <= PT_VEC;
                            expected_tag <= 128'h54bb623f9b22c73053fbfd315c8d511b;
                        end
                        5'd12: begin
                            mode <= 2'd1;
                            nonce <= NONCE_WRONG_VEC;
                            ad_len <= 8'd17;
                            data_len <= 8'd31;
                            xof_out_len <= 8'd0;
                            data_in <= 512'h0000000000000000000000000000000000000000000000000000000000000000000349217a27a54d826d41417778d6d85d285ce471c5018a74ac84775a5a0d02;
                            tag_in <= 128'h54bb623f9b22c73053fbfd315c8d511b;
                            check_kind <= CK_REJECT;
                            expected_len <= 8'd31;
                            expected_data <= PT_VEC;
                            expected_tag <= 128'h54bb623f9b22c73053fbfd315c8d511b;
                        end
                        5'd13: begin
                            mode <= 2'd2;
                            ad_len <= 8'd0;
                            data_len <= 8'd0;
                            xof_out_len <= 8'd0;
                            data_in <= MSG_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_HASH;
                            expected_len <= 8'd0;
                            expected_hash <= 256'hb2924d30aa3bd59b838f9b24aa70faa1649ba8de8f9ff2ca986b2f0f85e53b0b;
                        end
                        5'd14: begin
                            mode <= 2'd2;
                            ad_len <= 8'd0;
                            data_len <= 8'd1;
                            xof_out_len <= 8'd0;
                            data_in <= MSG_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_HASH;
                            expected_len <= 8'd0;
                            expected_hash <= 256'h4f2ec76bfa2dad161d4a24232b665732ae45b9087f7ca775df907a955953b120;
                        end
                        5'd15: begin
                            mode <= 2'd2;
                            ad_len <= 8'd0;
                            data_len <= 8'd19;
                            xof_out_len <= 8'd0;
                            data_in <= MSG_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_HASH;
                            expected_len <= 8'd0;
                            expected_hash <= 256'hc2bce02ff066e35148d3fb7640465b641fa0099c1ccb2e9f8f98eb65f813a2f0;
                        end
                        5'd16: begin
                            mode <= 2'd2;
                            ad_len <= 8'd0;
                            data_len <= 8'd64;
                            xof_out_len <= 8'd0;
                            data_in <= MSG_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_HASH;
                            expected_len <= 8'd0;
                            expected_hash <= 256'hcd72fe07e181eaf680e9c08affc67c19b9e93c3117f157dcdfafef0506fd3d95;
                        end
                        5'd17: begin
                            mode <= 2'd3;
                            ad_len <= 8'd0;
                            data_len <= 8'd0;
                            xof_out_len <= 8'd32;
                            data_in <= MSG_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_XOF;
                            expected_len <= 8'd32;
                            expected_xof <= 512'h0000000000000000000000000000000000000000000000000000000000000000c6953299b3d960d9e08e3833ed1fd9c22ee48adbac4ad8df398bf564615e3d47;
                        end
                        5'd18: begin
                            mode <= 2'd3;
                            ad_len <= 8'd0;
                            data_len <= 8'd19;
                            xof_out_len <= 8'd64;
                            data_in <= MSG_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_XOF;
                            expected_len <= 8'd64;
                            expected_xof <= 512'ha8533f60d13cdd515b54d9c98be21e248b75a77deb0f2fd763f2bea4b08aefd76ff07587ae797a076eb0aad271deea6fd74c25c8bd71f0f9c01782486e95ec15;
                        end
                        5'd19: begin
                            mode <= 2'd3;
                            ad_len <= 8'd0;
                            data_len <= 8'd64;
                            xof_out_len <= 8'd64;
                            data_in <= MSG_VEC;
                            tag_in <= 128'd0;
                            check_kind <= CK_XOF;
                            expected_len <= 8'd64;
                            expected_xof <= 512'h913ed16f6636bb68523a1022b33972aeb7c6e911847054b023f25eebe65491fe2e6225f1589e90b8ce60ce9d3ac0ed53d2f222f383256b6805aa1271ebb3a9ef;
                        end
                        default: begin
                            mode <= 2'd0;
                            ad_len <= 8'd0;
                            data_len <= 8'd0;
                            xof_out_len <= 8'd0;
                            check_kind <= CK_REJECT;
                        end
                    endcase
                    state <= ST_START;
                end

                ST_START: begin
                    core_start <= 1'b1;
                    state <= ST_WAIT;
                end

                ST_WAIT: begin
                    if (core_done) begin
                        state <= ST_CHECK;
                    end
                end

                ST_CHECK: begin
                    case (check_kind)
                        CK_AEAD_ENC: begin
                            pass_now = (!core_error && tag_ok &&
                                        prefix_equal(data_out, expected_data, expected_len) &&
                                        (tag_out == expected_tag));
                        end
                        CK_AEAD_DEC: begin
                            pass_now = (!core_error && tag_ok &&
                                        prefix_equal(data_out, expected_data, expected_len));
                        end
                        CK_REJECT: begin
                            pass_now = (!core_error && !tag_ok);
                        end
                        CK_HASH: begin
                            pass_now = (!core_error && (hash_out == expected_hash));
                        end
                        default: begin
                            pass_now = (!core_error &&
                                        prefix_equal(xof_out, expected_xof, expected_len));
                        end
                    endcase

                    result_valid <= 1'b1;
                    result_pass <= pass_now;
                    result_test_id <= test_idx + 5'd1;

                    if (pass_now) begin
                        pass_count <= pass_count + 1'b1;
                    end else begin
                        fail_count <= fail_count + 1'b1;
                    end

                    state <= ST_NEXT;
                end

                ST_NEXT: begin
                    if (test_idx == TOTAL_TESTS[4:0] - 5'd1) begin
                        done_all <= 1'b1;
                        state <= ST_END;
                    end else begin
                        test_idx <= test_idx + 1'b1;
                        state <= ST_SETUP;
                    end
                end

                ST_END: begin
                    state <= ST_END;
                end

                default: begin
                    state <= ST_IDLE;
                end
            endcase
        end
    end

    assign LEDG[0] = heartbeat[24];
    assign LEDG[1] = core_busy;
    assign LEDG[2] = done_all && (fail_count == 8'd0);
    assign LEDG[3] = done_all && (fail_count != 8'd0);
    assign LEDG[7:4] = test_idx[3:0];

    assign LEDR[7:0]   = pass_count;
    assign LEDR[15:8]  = fail_count;
    assign LEDR[17:16] = {2{done_all}};

endmodule
