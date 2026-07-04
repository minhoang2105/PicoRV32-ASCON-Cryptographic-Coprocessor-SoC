#include "memmap.h"
#include "uart.h"

static char hex_digit(uint8_t v) {
    v &= 0x0F;
    return (v < 10) ? (char)('0' + v) : (char)('A' + (v - 10));
}

void uart_putc(char c) {
    while ((mmio_read32(UART_STATUS) & 1u) == 0u) {
        ;
    }
    mmio_write32(UART_TXDATA, (uint32_t)(uint8_t)c);
}

void uart_puts(const char *s) {
    while (*s) {
        if (*s == '\n') uart_putc('\r');
        uart_putc(*s++);
    }
}

void uart_put_hex8(uint8_t v) {
    uart_putc(hex_digit(v >> 4));
    uart_putc(hex_digit(v));
}

void uart_put_hex32(uint32_t v) {
    uart_put_hex8((uint8_t)(v >> 24));
    uart_put_hex8((uint8_t)(v >> 16));
    uart_put_hex8((uint8_t)(v >> 8));
    uart_put_hex8((uint8_t)v);
}

void uart_put_bytes_hex(const uint8_t *buf, uint32_t len) {
    for (uint32_t i = 0; i < len; i++) {
        uart_put_hex8(buf[i]);
    }
}

int uart_getc_nonblock(void) {
    uint32_t v = mmio_read32(UART_RXDATA);
    if (v & 0x80000000u)
        return (int)(v & 0xFFu);
    return -1;
}
