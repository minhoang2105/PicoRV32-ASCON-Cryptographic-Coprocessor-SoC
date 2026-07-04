library verilog;
use verilog.vl_types.all;
entity ascon_core_full is
    generic(
        MAX_BYTES       : integer := 128
    );
    port(
        clk             : in     vl_logic;
        rst_n           : in     vl_logic;
        start           : in     vl_logic;
        mode            : in     vl_logic_vector(1 downto 0);
        key             : in     vl_logic_vector(127 downto 0);
        nonce           : in     vl_logic_vector(127 downto 0);
        ad_len          : in     vl_logic_vector(7 downto 0);
        data_len        : in     vl_logic_vector(7 downto 0);
        xof_out_len     : in     vl_logic_vector(7 downto 0);
        ad_in           : in     vl_logic_vector;
        data_in         : in     vl_logic_vector;
        tag_in          : in     vl_logic_vector(127 downto 0);
        data_out        : out    vl_logic_vector;
        hash_out        : out    vl_logic_vector(255 downto 0);
        xof_out         : out    vl_logic_vector;
        tag_out         : out    vl_logic_vector(127 downto 0);
        busy            : out    vl_logic;
        done            : out    vl_logic;
        tag_ok          : out    vl_logic;
        error           : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of MAX_BYTES : constant is 2;
end ascon_core_full;
