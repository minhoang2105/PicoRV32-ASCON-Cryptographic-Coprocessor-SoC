#include "memmap.h"
#include "ascon_hw.h"
#include "uart.h"

static uint32_t pack4_le(const uint8_t *p, uint32_t n) {
    uint32_t v = 0;
    if (n > 0) v |= ((uint32_t)p[0]) << 0;
    if (n > 1) v |= ((uint32_t)p[1]) << 8;
    if (n > 2) v |= ((uint32_t)p[2]) << 16;
    if (n > 3) v |= ((uint32_t)p[3]) << 24;
    return v;
}

static void unpack4_le(uint32_t v, uint8_t *p, uint32_t n) {
    if (n > 0) p[0] = (uint8_t)(v >> 0);
    if (n > 1) p[1] = (uint8_t)(v >> 8);
    if (n > 2) p[2] = (uint8_t)(v >> 16);
    if (n > 3) p[3] = (uint8_t)(v >> 24);
}

static void write_bytes(uint32_t base, const uint8_t *buf, uint32_t len) {
    uint32_t i = 0;
    while (i < len) {
        uint32_t n = (len - i >= 4u) ? 4u : (len - i);
        mmio_write32(base + i, pack4_le(buf + i, n));
        i += 4u;
    }
}

static void read_bytes(uint32_t base, uint8_t *buf, uint32_t len) {
    uint32_t i = 0;
    while (i < len) {
        uint32_t n = (len - i >= 4u) ? 4u : (len - i);
        uint32_t v = mmio_read32(base + i);
        unpack4_le(v, buf + i, n);
        i += 4u;
    }
}

static uint32_t ascon_start_and_wait(uint32_t mode, uint32_t ad_len, uint32_t data_len, uint32_t xof_len) {
    uart_puts("    [CPU MMIO] Resetting Control/Status flags...\r\n");
    mmio_write32(ASCON_CTRL, 0x00000002u); // clear sticky done/status
    
    uart_puts("    [CPU MMIO] Writing registers: MODE=0x");
    uart_put_hex8((uint8_t)mode);
    uart_puts(", AD_LEN=");
    uart_put_hex8((uint8_t)ad_len);
    uart_puts(", DATA_LEN=");
    uart_put_hex8((uint8_t)data_len);
    uart_puts("\r\n");
    
    mmio_write32(ASCON_MODE, mode);
    mmio_write32(ASCON_AD_LEN, ad_len);
    mmio_write32(ASCON_DATA_LEN, data_len);
    mmio_write32(ASCON_XOF_LEN, xof_len);
    
    uart_puts("    [CPU MMIO] Triggering START command pulse (offset 0x000)\r\n");
    mmio_write32(ASCON_CTRL, 0x00000001u); // start pulse

    uint32_t status;
    uint32_t poll_count = 0;
    uart_puts("    [CPU MMIO] Polling STATUS at 0x20004004... ");
    do {
        status = mmio_read32(ASCON_STATUS);
        poll_count++;
    } while ((status & ASCON_STATUS_DONE) == 0u);
    
    uart_puts("DONE! (polled ");
    uart_put_hex32(poll_count);
    uart_puts(" times, STATUS = 0x");
    uart_put_hex32(status);
    uart_puts(")\r\n");

    return status;
}

void ascon_hw_write_key_nonce(const uint8_t key[16], const uint8_t nonce[16]) {
    uart_puts("    [CPU MMIO] Writing 128-bit KEY to offset 0x020...\r\n");
    write_bytes(ASCON_KEY, key, 16);
    uart_puts("    [CPU MMIO] Writing 128-bit NONCE to offset 0x030...\r\n");
    write_bytes(ASCON_NONCE, nonce, 16);
}

uint32_t ascon_hw_encrypt(const uint8_t *ad, uint8_t ad_len,
                          const uint8_t *pt, uint8_t pt_len,
                          uint8_t *ct, uint8_t tag[16]) {
    if (ad_len) {
        uart_puts("    [CPU MMIO] Writing AD to buffer at offset 0x100...\r\n");
        write_bytes(ASCON_AD_BUF, ad, ad_len);
    }
    if (pt_len) {
        uart_puts("    [CPU MMIO] Writing Plaintext to buffer at offset 0x200...\r\n");
        write_bytes(ASCON_DATA_IN, pt, pt_len);
    }
    uint32_t st = ascon_start_and_wait(ASCON_MODE_ENC, ad_len, pt_len, 0u);
    if (pt_len) {
        uart_puts("    [CPU MMIO] Reading Ciphertext from buffer at offset 0x300...\r\n");
        read_bytes(ASCON_DATA_OUT, ct, pt_len);
    }
    uart_puts("    [CPU MMIO] Reading 128-bit Tag from offset 0x050...\r\n");
    read_bytes(ASCON_TAG_OUT, tag, 16);
    return st;
}

uint32_t ascon_hw_decrypt(const uint8_t *ad, uint8_t ad_len,
                          const uint8_t *ct, uint8_t ct_len,
                          const uint8_t tag[16], uint8_t *pt) {
    if (ad_len) {
        uart_puts("    [CPU MMIO] Writing AD to buffer at offset 0x100...\r\n");
        write_bytes(ASCON_AD_BUF, ad, ad_len);
    }
    if (ct_len) {
        uart_puts("    [CPU MMIO] Writing Ciphertext to buffer at offset 0x200...\r\n");
        write_bytes(ASCON_DATA_IN, ct, ct_len);
    }
    uart_puts("    [CPU MMIO] Writing expected Tag to offset 0x040...\r\n");
    write_bytes(ASCON_TAG_IN, tag, 16);
    uint32_t st = ascon_start_and_wait(ASCON_MODE_DEC, ad_len, ct_len, 0u);
    if (ct_len) {
        uart_puts("    [CPU MMIO] Reading Decrypted Plaintext from buffer at offset 0x300...\r\n");
        read_bytes(ASCON_DATA_OUT, pt, ct_len);
    }
    return st;
}

uint32_t ascon_hw_hash256(const uint8_t *msg, uint8_t msg_len, uint8_t hash[32]) {
    if (msg_len) {
        uart_puts("    [CPU MMIO] Writing Message to buffer at offset 0x200...\r\n");
        write_bytes(ASCON_DATA_IN, msg, msg_len);
    }
    uint32_t st = ascon_start_and_wait(ASCON_MODE_HASH256, 0u, msg_len, 0u);
    uart_puts("    [CPU MMIO] Reading 256-bit Hash Digest from offset 0x400...\r\n");
    read_bytes(ASCON_HASH_OUT, hash, 32);
    return st;
}

uint32_t ascon_hw_xof128(const uint8_t *msg, uint8_t msg_len, uint8_t *out, uint8_t out_len) {
    if (msg_len) {
        uart_puts("    [CPU MMIO] Writing Message to buffer at offset 0x200...\r\n");
        write_bytes(ASCON_DATA_IN, msg, msg_len);
    }
    uint32_t st = ascon_start_and_wait(ASCON_MODE_XOF128, 0u, msg_len, out_len);
    if (out_len) {
        uart_puts("    [CPU MMIO] Reading XOF Output from offset 0x500...\r\n");
        read_bytes(ASCON_XOF_OUT, out, out_len);
    }
    return st;
}
