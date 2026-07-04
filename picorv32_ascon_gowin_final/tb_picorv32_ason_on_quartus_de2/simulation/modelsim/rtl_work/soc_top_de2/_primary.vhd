library verilog;
use verilog.vl_types.all;
entity soc_top_de2 is
    generic(
        MEMFILE         : string  := "firmware/firmware.hex";
        UART_CLK_DIV    : integer := 434;
        ROM_ADDR_WIDTH  : integer := 11;
        RAM_ADDR_WIDTH  : integer := 11
    );
    port(
        CLOCK_50        : in     vl_logic;
        KEY             : in     vl_logic_vector(3 downto 0);
        LEDG            : out    vl_logic_vector(8 downto 0);
        LEDR            : out    vl_logic_vector(17 downto 0);
        UART_TXD        : out    vl_logic;
        UART_RXD        : in     vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of MEMFILE : constant is 1;
    attribute mti_svvh_generic_type of UART_CLK_DIV : constant is 1;
    attribute mti_svvh_generic_type of ROM_ADDR_WIDTH : constant is 1;
    attribute mti_svvh_generic_type of RAM_ADDR_WIDTH : constant is 1;
end soc_top_de2;
