#include <stdint.h>
#include "uart.h"
#include "ascon_hw.h"
#include "memmap.h"

#define RAM_TEST_BASE 0x10000000u
#define GPIO_BASE     0x20002000u
#define GPIO_OUT      (*(volatile uint32_t *)(GPIO_BASE + 0x00u))

static uint8_t key[16];
static uint8_t nonce[16];
static uint8_t ad[16];
static uint8_t pt[16];
static uint8_t ct[16];
static uint8_t tag[16];
static uint8_t dec[16];
static uint8_t hash[32];
static uint8_t xof[16];

static void delay(volatile uint32_t n)
{
    while (n--) {
        __asm__ volatile ("nop");
    }
}

static void init_vectors(void)
{
    uint32_t i;
    for (i = 0; i < 16; i++) {
        key[i]   = (uint8_t)i;
        nonce[i] = (uint8_t)(0x10u + i);
        ad[i]    = (uint8_t)(0xA0u + i);
        pt[i]    = (uint8_t)(0x30u + i);
        ct[i]    = 0;
        tag[i]   = 0;
        dec[i]   = 0;
        xof[i]   = 0;
    }
    for (i = 0; i < 32; i++) hash[i] = 0;
}

static int test_ram(void)
{
    volatile uint32_t *ram = (volatile uint32_t *)RAM_TEST_BASE;

    ram[0] = 0x12345678u;
    ram[1] = 0xA5A5A5A5u;
    ram[2] = 0xDEADBEEFu;

    if (ram[0] != 0x12345678u) return 0;
    if (ram[1] != 0xA5A5A5A5u) return 0;
    if (ram[2] != 0xDEADBEEFu) return 0;
    return 1;
}

static int mem_equal(const uint8_t *a, const uint8_t *b, uint32_t len)
{
    uint32_t i;
    for (i = 0; i < len; i++) {
        if (a[i] != b[i]) return 0;
    }
    return 1;
}

int main(void)
{
    uint32_t st;
    uint32_t loop = 0;

    uart_puts("\r\n================================\r\n");
    uart_puts("ACG525 PicoRV32 + ASCON UART TEST\r\n");
    uart_puts("Clock: 50 MHz, UART: 115200 8N1\r\n");
    uart_puts("ASCON_BASE = 0x");
    uart_put_hex32(ASCON_BASE);
    uart_puts("\r\n");

    if (test_ram()) {
        uart_puts("RAM TEST     : PASS\r\n");
    } else {
        uart_puts("RAM TEST     : FAIL\r\n");
    }

    st = mmio_read32(ASCON_STATUS);
    uart_puts("ASCON STATUS : 0x");
    uart_put_hex32(st);
    uart_puts("\r\n");

    init_vectors();
    ascon_hw_write_key_nonce(key, nonce);

    st = ascon_hw_hash256((const uint8_t *)"abc", 3, hash);
    uart_puts("HASH STATUS  : 0x");
    uart_put_hex32(st);
    uart_puts("\r\n");
    uart_puts("HASH(abc)    : ");
    uart_put_bytes_hex(hash, 32);
    uart_puts("\r\n");

    st = ascon_hw_xof128((const uint8_t *)"abc", 3, xof, 16);
    uart_puts("XOF STATUS   : 0x");
    uart_put_hex32(st);
    uart_puts("\r\n");
    uart_puts("XOF(abc)[16] : ");
    uart_put_bytes_hex(xof, 16);
    uart_puts("\r\n");

    st = ascon_hw_encrypt(ad, 16, pt, 16, ct, tag);
    uart_puts("ENC STATUS   : 0x");
    uart_put_hex32(st);
    uart_puts("\r\n");
    uart_puts("PLAINTEXT    : ");
    uart_put_bytes_hex(pt, 16);
    uart_puts("\r\n");
    uart_puts("CIPHERTEXT   : ");
    uart_put_bytes_hex(ct, 16);
    uart_puts("\r\n");
    uart_puts("TAG          : ");
    uart_put_bytes_hex(tag, 16);
    uart_puts("\r\n");

    st = ascon_hw_decrypt(ad, 16, ct, 16, tag, dec);
    uart_puts("DEC STATUS   : 0x");
    uart_put_hex32(st);
    uart_puts("\r\n");
    uart_puts("DECRYPTED    : ");
    uart_put_bytes_hex(dec, 16);
    uart_puts("\r\n");

    if ((st & ASCON_STATUS_TAG_OK) && mem_equal(pt, dec, 16)) {
        uart_puts("AEAD LOOPBACK: PASS\r\n");
    } else {
        uart_puts("AEAD LOOPBACK: FAIL\r\n");
    }

    uart_puts("BRINGUP DONE : PASS IF ABOVE TESTS PASS\r\n");
    uart_puts("================================\r\n");

    while (1) {
        GPIO_OUT = loop & 0x7u;
        loop++;
        delay(500000u);
    }

    return 0;
}
