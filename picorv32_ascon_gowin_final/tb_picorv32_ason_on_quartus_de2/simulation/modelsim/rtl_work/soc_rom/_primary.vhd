library verilog;
use verilog.vl_types.all;
entity soc_rom is
    generic(
        MEMFILE         : string  := "";
        ADDR_WIDTH      : integer := 14
    );
    port(
        clk             : in     vl_logic;
        valid           : in     vl_logic;
        addr            : in     vl_logic_vector(31 downto 0);
        ready           : out    vl_logic;
        rdata           : out    vl_logic_vector(31 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of MEMFILE : constant is 1;
    attribute mti_svvh_generic_type of ADDR_WIDTH : constant is 1;
end soc_rom;
