library verilog;
use verilog.vl_types.all;
entity real_uart_mmio is
    generic(
        CLK_DIV         : integer := 434
    );
    port(
        clk             : in     vl_logic;
        resetn          : in     vl_logic;
        valid           : in     vl_logic;
        addr            : in     vl_logic_vector(31 downto 0);
        wdata           : in     vl_logic_vector(31 downto 0);
        wstrb           : in     vl_logic_vector(3 downto 0);
        ready           : out    vl_logic;
        rdata           : out    vl_logic_vector(31 downto 0);
        uart_tx         : out    vl_logic;
        uart_rx         : in     vl_logic;
        irq_rx          : out    vl_logic
    );
    attribute mti_svvh_generic_type : integer;
    attribute mti_svvh_generic_type of CLK_DIV : constant is 2;
end real_uart_mmio;
