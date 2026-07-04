library verilog;
use verilog.vl_types.all;
entity soc_ram is
    generic(
        ADDR_WIDTH      : integer := 14
    );
    port(
        clk             : in     vl_logic;
        resetn          : in     vl_logic;
        valid           : in     vl_logic;
        addr            : in     vl_logic_vector(31 downto 0);
        wdata           : in     vl_logic_vector(31 downto 0);
        wstrb           : in     vl_logic_vector(3 downto 0);
        ready           : out    vl_logic;
        rdata           : out    vl_logic_vector(31 downto 0)
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of ADDR_WIDTH : constant is 1;
end soc_ram;
