library verilog;
use verilog.vl_types.all;
entity soc_top is
    generic(
        MEMFILE         : string  := "";
        UART_CLK_DIV    : integer := 434;
        ROM_ADDR_WIDTH  : integer := 14;
        RAM_ADDR_WIDTH  : integer := 14;
        STACK_TOP       : integer := 268500988
    );
    port(
        clk             : in     vl_logic;
        resetn          : in     vl_logic;
        uart_rx         : in     vl_logic;
        uart_tx         : out    vl_logic;
        gpio_in         : in     vl_logic_vector(31 downto 0);
        gpio_out        : out    vl_logic_vector(31 downto 0);
        trap            : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of MEMFILE : constant is 1;
    attribute mti_svvh_generic_type of UART_CLK_DIV : constant is 1;
    attribute mti_svvh_generic_type of ROM_ADDR_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of RAM_ADDR_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of STACK_TOP : constant is 1;
end soc_top;
