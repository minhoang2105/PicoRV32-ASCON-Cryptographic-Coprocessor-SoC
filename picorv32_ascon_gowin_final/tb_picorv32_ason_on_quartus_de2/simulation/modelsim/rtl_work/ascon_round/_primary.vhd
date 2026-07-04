library verilog;
use verilog.vl_types.all;
entity ascon_round is
    port(
        x0_i            : in     vl_logic_vector(63 downto 0);
        x1_i            : in     vl_logic_vector(63 downto 0);
        x2_i            : in     vl_logic_vector(63 downto 0);
        x3_i            : in     vl_logic_vector(63 downto 0);
        x4_i            : in     vl_logic_vector(63 downto 0);
        rc_i            : in     vl_logic_vector(7 downto 0);
        x0_o            : out    vl_logic_vector(63 downto 0);
        x1_o            : out    vl_logic_vector(63 downto 0);
        x2_o            : out    vl_logic_vector(63 downto 0);
        x3_o            : out    vl_logic_vector(63 downto 0);
        x4_o            : out    vl_logic_vector(63 downto 0)
    );
end ascon_round;
