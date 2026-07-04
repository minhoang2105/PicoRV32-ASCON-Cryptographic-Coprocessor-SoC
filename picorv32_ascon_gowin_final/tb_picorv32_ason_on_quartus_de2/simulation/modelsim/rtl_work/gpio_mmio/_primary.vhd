library verilog;
use verilog.vl_types.all;
entity gpio_mmio is
    port(
        clk             : in     vl_logic;
        resetn          : in     vl_logic;
        valid           : in     vl_logic;
        addr            : in     vl_logic_vector(31 downto 0);
        wdata           : in     vl_logic_vector(31 downto 0);
        wstrb           : in     vl_logic_vector(3 downto 0);
        ready           : out    vl_logic;
        rdata           : out    vl_logic_vector(31 downto 0);
        gpio_in         : in     vl_logic_vector(31 downto 0);
        gpio_out        : out    vl_logic_vector(31 downto 0)
    );
end gpio_mmio;
