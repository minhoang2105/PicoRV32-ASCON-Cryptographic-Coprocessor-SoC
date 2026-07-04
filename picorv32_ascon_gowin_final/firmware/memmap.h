#ifndef MEMMAP_H
#define MEMMAP_H

#include <stdint.h>

#define ROM_BASE    0x00000000u
#define RAM_BASE    0x10000000u
#define UART_BASE   0x20000000u
#define GPIO_BASE   0x20002000u
#define CMU_BASE    0x20003000u
#define ASCON_BASE  0x20004000u

#define UART_TXDATA   (UART_BASE + 0x00u)
#define UART_STATUS   (UART_BASE + 0x04u)  // bit0=tx_ready
#define UART_RXDATA   (UART_BASE + 0x08u)  // bit31=rx_valid, bit7:0=data

#define ASCON_CTRL      (ASCON_BASE + 0x000u)
#define ASCON_STATUS    (ASCON_BASE + 0x004u)
#define ASCON_MODE      (ASCON_BASE + 0x008u)
#define ASCON_AD_LEN    (ASCON_BASE + 0x00Cu)
#define ASCON_DATA_LEN  (ASCON_BASE + 0x010u)
#define ASCON_XOF_LEN   (ASCON_BASE + 0x014u)
#define ASCON_KEY       (ASCON_BASE + 0x020u)
#define ASCON_NONCE     (ASCON_BASE + 0x030u)
#define ASCON_TAG_IN    (ASCON_BASE + 0x040u)
#define ASCON_TAG_OUT   (ASCON_BASE + 0x050u)
#define ASCON_AD_BUF    (ASCON_BASE + 0x100u)
#define ASCON_DATA_IN   (ASCON_BASE + 0x200u)
#define ASCON_DATA_OUT  (ASCON_BASE + 0x300u)
#define ASCON_HASH_OUT  (ASCON_BASE + 0x400u)
#define ASCON_XOF_OUT   (ASCON_BASE + 0x500u)

#define ASCON_MODE_ENC      0u
#define ASCON_MODE_DEC      1u
#define ASCON_MODE_HASH256  2u
#define ASCON_MODE_XOF128   3u

// Hardware buffer size – must match MAX_BYTES in soc_top.v ascon_mmio instantiation.
// Firmware must NOT pass ad_len, data_len, or xof_out_len greater than this value.
#define ASCON_MAX_BYTES     8u

#define ASCON_STATUS_BUSY   (1u << 0)
#define ASCON_STATUS_DONE   (1u << 1)
#define ASCON_STATUS_TAG_OK (1u << 2)
#define ASCON_STATUS_ERROR  (1u << 3)

static inline void mmio_write32(uint32_t addr, uint32_t value) {
    *(volatile uint32_t *)addr = value;
}

static inline uint32_t mmio_read32(uint32_t addr) {
    return *(volatile uint32_t *)addr;
}

#endif
