library verilog;
use verilog.vl_types.all;
entity ascon_mmio is
    generic(
        MAX_BYTES       : integer := 128
    );
    port(
        clk             : in     vl_logic;
        core_clk        : in     vl_logic;
        resetn          : in     vl_logic;
        valid           : in     vl_logic;
        addr            : in     vl_logic_vector(31 downto 0);
        wdata           : in     vl_logic_vector(31 downto 0);
        wstrb           : in     vl_logic_vector(3 downto 0);
        ready           : out    vl_logic;
        rdata           : out    vl_logic_vector(31 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of MAX_BYTES : constant is 2;
end ascon_mmio;
