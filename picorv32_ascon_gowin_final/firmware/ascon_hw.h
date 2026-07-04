#ifndef ASCON_HW_H
#define ASCON_HW_H

#include <stdint.h>

void ascon_hw_write_key_nonce(const uint8_t key[16], const uint8_t nonce[16]);
uint32_t ascon_hw_encrypt(const uint8_t *ad, uint8_t ad_len,
                          const uint8_t *pt, uint8_t pt_len,
                          uint8_t *ct, uint8_t tag[16]);
uint32_t ascon_hw_decrypt(const uint8_t *ad, uint8_t ad_len,
                          const uint8_t *ct, uint8_t ct_len,
                          const uint8_t tag[16], uint8_t *pt);
uint32_t ascon_hw_hash256(const uint8_t *msg, uint8_t msg_len, uint8_t hash[32]);
uint32_t ascon_hw_xof128(const uint8_t *msg, uint8_t msg_len, uint8_t *out, uint8_t out_len);

#endif
