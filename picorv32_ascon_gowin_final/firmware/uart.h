#ifndef UART_H
#define UART_H

#include <stdint.h>

void uart_putc(char c);
void uart_puts(const char *s);
void uart_put_hex8(uint8_t v);
void uart_put_hex32(uint32_t v);
void uart_put_bytes_hex(const uint8_t *buf, uint32_t len);
int  uart_getc_nonblock(void);

#endif
