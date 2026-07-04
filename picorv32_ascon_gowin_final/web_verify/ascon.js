"use strict";
/* =====================================================================
 * ascon.js — ASCON Reference Implementation matching ascon_top.v hardware
 *
 * CRITICAL: This implementation uses LITTLE-ENDIAN byte packing,
 * exactly matching the Verilog hardware (byte 0 = bits [7:0]).
 *
 * Constants from ascon_top.v:
 *   ASCON_128A_IV = 64'h00001000808c0001  → variant=1, a=12, b=8, rate=16
 *   ASCON_HASH_IV = 64'h0000080100cc0002  → variant=2, a=12, b=12, hash=256, rate=8
 *   ASCON_XOF_IV  = 64'h0000080000cc0003  → variant=3, a=12, b=12, rate=8
 *
 * pad_word(n) from Verilog:
 *   n=0 → 0x0000000000000001  (pad byte at position 0)
 *   n=1 → 0x0000000000000100
 *   ...
 *   n=7 → 0x0100000000000000
 *
 * Round constants (same order as hardware rc_by_index):
 *   idx 0 = 0xf0, idx 1 = 0xe1, ..., idx 11 = 0x4b
 * ===================================================================== */

const MASK64 = (1n << 64n) - 1n;

/* ---- ROTR64: right rotation (same as Verilog: (x >> n) | (x << (64-n))) ---- */
const rotr64 = (x, n) => ((x >> BigInt(n)) | (x << BigInt(64 - n))) & MASK64;

/* ---- Round constants (matches rc_by_index in Verilog) ---- */
const RC = [0xf0, 0xe1, 0xd2, 0xc3, 0xb4, 0xa5, 0x96, 0x87, 0x78, 0x69, 0x5a, 0x4b];

/* ---- ASCON permutation (matches ascon_round.v) ---- */
/* NOTE: round constant is XORed into x2 low byte (bits [7:0]) — little-endian */
function ascon_permutation(S, rounds) {
  const start = 12 - rounds;
  for (let r = start; r < 12; r++) {
    /* Add round constant to x2 low byte */
    S[2] ^= BigInt(RC[r]);

    /* Substitution layer — identical to Verilog */
    const s0 = S[0] ^ S[4];
    const s4 = S[4] ^ S[3];
    const s2 = S[2] ^ S[1];
    const s1 = S[1];
    const s3 = S[3];

    const t0 = (s0 ^ (~s1 & MASK64) & s2) & MASK64;
    const t1 = (s1 ^ (~s2 & MASK64) & s3) & MASK64;
    const t2 = (s2 ^ (~s3 & MASK64) & s4) & MASK64;
    const t3 = (s3 ^ (~s4 & MASK64) & s0) & MASK64;
    const t4 = (s4 ^ (~s0 & MASK64) & s1) & MASK64;

    const p1 = (t1 ^ t0) & MASK64;
    const p0 = (t0 ^ t4) & MASK64;
    const p3 = (t3 ^ t2) & MASK64;
    const p2 = (~t2) & MASK64;
    const p4 = t4;

    /* Linear diffusion layer */
    S[0] = (p0 ^ rotr64(p0, 19) ^ rotr64(p0, 28)) & MASK64;
    S[1] = (p1 ^ rotr64(p1, 61) ^ rotr64(p1, 39)) & MASK64;
    S[2] = (p2 ^ rotr64(p2,  1) ^ rotr64(p2,  6)) & MASK64;
    S[3] = (p3 ^ rotr64(p3, 10) ^ rotr64(p3, 17)) & MASK64;
    S[4] = (p4 ^ rotr64(p4,  7) ^ rotr64(p4, 41)) & MASK64;
  }
}

/* ============================================================
 * load64: read n bytes from byte array (little-endian)
 * byte[off+0] → bits[7:0], byte[off+1] → bits[15:8], ...
 * Matches Verilog: tmp[8*j +: 8] = vec[8*(off+j) +: 8]
 * ============================================================ */
function load64(bytes, offset, n) {
  let v = 0n;
  for (let j = 0; j < n; j++) {
    v |= BigInt(bytes[offset + j] & 0xFF) << BigInt(8 * j);
  }
  return v & MASK64;
}

/* ============================================================
 * store64: write n bytes from 64-bit word (little-endian)
 * bits[7:0] → byte[0], bits[15:8] → byte[1], ...
 * ============================================================ */
function store64(word, n) {
  const out = [];
  for (let j = 0; j < n; j++) {
    out.push(Number((word >> BigInt(8 * j)) & 0xFFn));
  }
  return out;
}

/* ============================================================
 * pad_word: padding byte at position n (little-endian)
 * n=0 → 0x0000000000000001 (byte 0 = 0x01)
 * n=1 → 0x0000000000000100 (byte 1 = 0x01)
 * Matches Verilog pad_word function exactly.
 * ============================================================ */
function pad_word(n) {
  return (1n << BigInt(8 * n)) & MASK64;
}

/* ============================================================
 * clearbytes: clear bottom n bytes of word
 * Matches Verilog clearbytes(word, n)
 * ============================================================ */
function clearbytes(word, n) {
  let tmp = word;
  for (let j = 0; j < n; j++) {
    tmp &= ~(0xFFn << BigInt(8 * j));
    tmp &= MASK64;
  }
  return tmp;
}

/* ============================================================
 * IVs (little-endian 64-bit constants from Verilog)
 * ============================================================ */
const ASCON_128A_IV = 0x00001000808c0001n; // AEAD-128a: a=12, b=8, rate=16
const ASCON_HASH_IV = 0x0000080100cc0002n; // Hash-256:  a=12, b=12, rate=8
const ASCON_XOF_IV  = 0x0000080000cc0003n; // XOF-128:   a=12, b=12, rate=8
const DSEP          = 0x8000000000000000n; // domain separation

/* ============================================================
 * ASCON-HASH256
 * Matches ST_HASH_ABSORB / ST_HASH_SQUEEZE in Verilog
 * ============================================================ */
function ascon_hash256(message) {
  const msg = Array.isArray(message) ? message : Array.from(message);
  const len = msg.length;

  /* Initialization */
  const S = [ASCON_HASH_IV, 0n, 0n, 0n, 0n];
  ascon_permutation(S, 12);

  /* Absorb (ST_HASH_ABSORB logic) */
  let offset = 0;
  let rem = len;

  while (rem >= 8) {
    S[0] ^= load64(msg, offset, 8);
    offset += 8;
    rem -= 8;
    ascon_permutation(S, 12); // p12 between full blocks
  }
  /* Final partial block with padding */
  S[0] ^= load64(msg, offset, rem) ^ pad_word(rem);

  /* Squeeze 32 bytes (ST_HASH_SQUEEZE) */
  ascon_permutation(S, 12);
  const hash = [];
  let out_rem = 32;
  let out_offset = 0;
  while (out_rem > 0) {
    const chunk = Math.min(8, out_rem);
    hash.push(...store64(S[0], chunk));
    out_offset += chunk;
    out_rem -= chunk;
    if (out_rem > 0) ascon_permutation(S, 12);
  }
  return hash;
}

/* ============================================================
 * ASCON-XOF128
 * Same absorb as HASH but different IV; squeeze up to out_len
 * ============================================================ */
function ascon_xof128(message, out_len) {
  const msg = Array.isArray(message) ? message : Array.from(message);
  const len = msg.length;

  const S = [ASCON_XOF_IV, 0n, 0n, 0n, 0n];
  ascon_permutation(S, 12);

  let offset = 0, rem = len;
  while (rem >= 8) {
    S[0] ^= load64(msg, offset, 8);
    offset += 8; rem -= 8;
    ascon_permutation(S, 12);
  }
  S[0] ^= load64(msg, offset, rem) ^ pad_word(rem);

  ascon_permutation(S, 12);
  const out = [];
  let out_rem = out_len;
  while (out_rem > 0) {
    const chunk = Math.min(8, out_rem);
    out.push(...store64(S[0], chunk));
    out_rem -= chunk;
    if (out_rem > 0) ascon_permutation(S, 12);
  }
  return out;
}

/* ============================================================
 * ASCON-128a AEAD — Initialization
 * Uses ASCON_128A_IV, rate=16, b=8
 * Matches ST_IDLE → ST_AEAD_INIT_DONE in Verilog
 * ============================================================ */
function aead128a_init(S, key, nonce) {
  const K0 = load64(key, 0, 8);
  const K1 = load64(key, 8, 8);
  const N0 = load64(nonce, 0, 8);
  const N1 = load64(nonce, 8, 8);
  S[0] = ASCON_128A_IV;
  S[1] = K0;
  S[2] = K1;
  S[3] = N0;
  S[4] = N1;
  ascon_permutation(S, 12);
  S[3] ^= K0; S[3] &= MASK64;
  S[4] ^= K1; S[4] &= MASK64;
}

/* ============================================================
 * ASCON-128a AEAD — Absorb AD
 * Rate = 16 bytes, b = 8
 * Matches ST_AEAD_AD in Verilog
 * ============================================================ */
function aead128a_absorb_ad(S, ad) {
  const len = ad.length;
  if (len === 0) {
    /* No AD: skip permutation, just domain sep */
    S[4] ^= DSEP; S[4] &= MASK64;
    return;
  }
  let offset = 0, rem = len;

  while (rem >= 16) {
    S[0] ^= load64(ad, offset, 8);
    S[1] ^= load64(ad, offset + 8, 8);
    offset += 16; rem -= 16;
    ascon_permutation(S, 8);
  }
  /* Final partial block */
  if (rem >= 8) {
    S[0] ^= load64(ad, offset, 8);
    S[1] ^= load64(ad, offset + 8, rem - 8) ^ pad_word(rem - 8);
  } else {
    S[0] ^= load64(ad, offset, rem) ^ pad_word(rem);
  }
  ascon_permutation(S, 8);

  /* Domain separation */
  S[4] ^= DSEP; S[4] &= MASK64;
}

/* ============================================================
 * ASCON-128a Encrypt
 * ============================================================ */
function ascon128a_encrypt(key, nonce, ad, pt) {
  const S = [0n, 0n, 0n, 0n, 0n];
  aead128a_init(S, key, nonce);
  aead128a_absorb_ad(S, ad);

  const K0 = load64(key, 0, 8);
  const K1 = load64(key, 8, 8);

  const ct = [];
  let offset = 0;
  let rem = pt.length;

  /* Full 16-byte blocks */
  while (rem >= 16) {
    S[0] ^= load64(pt, offset, 8);
    S[1] ^= load64(pt, offset + 8, 8);
    ct.push(...store64(S[0], 8));
    ct.push(...store64(S[1], 8));
    offset += 16; rem -= 16;
    ascon_permutation(S, 8);
  }
  /* Final partial block */
  if (rem >= 8) {
    S[0] ^= load64(pt, offset, 8);
    S[1] ^= load64(pt, offset + 8, rem - 8) ^ pad_word(rem - 8);
    ct.push(...store64(S[0], 8));
    ct.push(...store64(S[1], rem - 8));
  } else {
    S[0] ^= load64(pt, offset, rem) ^ pad_word(rem);
    ct.push(...store64(S[0], rem));
  }

  /* Finalize */
  S[2] ^= K0; S[2] &= MASK64;
  S[3] ^= K1; S[3] &= MASK64;
  ascon_permutation(S, 12);
  S[3] ^= K0; S[3] &= MASK64;
  S[4] ^= K1; S[4] &= MASK64;

  /* tag = {x4, x3} little-endian — matches Verilog: tag_out = {x4^K1, x3^K0} */
  const tag = [...store64(S[3], 8), ...store64(S[4], 8)];
  return { ct, tag };
}

/* ============================================================
 * ASCON-128a Decrypt
 * ============================================================ */
function ascon128a_decrypt(key, nonce, ad, ct, tag) {
  const S = [0n, 0n, 0n, 0n, 0n];
  aead128a_init(S, key, nonce);
  aead128a_absorb_ad(S, ad);

  const K0 = load64(key, 0, 8);
  const K1 = load64(key, 8, 8);

  const pt = [];
  let offset = 0;
  let rem = ct.length;

  while (rem >= 16) {
    const c0 = load64(ct, offset, 8);
    const c1 = load64(ct, offset + 8, 8);
    pt.push(...store64(S[0] ^ c0, 8));
    pt.push(...store64(S[1] ^ c1, 8));
    S[0] = c0;
    S[1] = c1;
    offset += 16; rem -= 16;
    ascon_permutation(S, 8);
  }
  if (rem >= 8) {
    const c0 = load64(ct, offset, 8);
    const c1 = load64(ct, offset + 8, rem - 8);
    pt.push(...store64(S[0] ^ c0, 8));
    pt.push(...store64(S[1] ^ c1, rem - 8));
    S[0] = c0;
    S[1] = (clearbytes(S[1], rem - 8) | c1) ^ pad_word(rem - 8);
  } else {
    const c0 = load64(ct, offset, rem);
    pt.push(...store64(S[0] ^ c0, rem));
    S[0] = (clearbytes(S[0], rem) | c0) ^ pad_word(rem);
  }

  /* Finalize */
  S[2] ^= K0; S[2] &= MASK64;
  S[3] ^= K1; S[3] &= MASK64;
  ascon_permutation(S, 12);
  S[3] ^= K0; S[3] &= MASK64;
  S[4] ^= K1; S[4] &= MASK64;

  /* Check tag */
  const comp_tag = [...store64(S[3], 8), ...store64(S[4], 8)];
  let tag_ok = true;
  for (let i = 0; i < 16; i++) {
    if (comp_tag[i] !== tag[i]) { tag_ok = false; break; }
  }
  return { pt, tag_ok, comp_tag };
}

/* ============================================================
 * Hex utilities
 * ============================================================ */
function hex_decode(s) {
  s = s.replace(/\s+/g, '').toUpperCase();
  if (s.length % 2 !== 0) throw new Error('Odd hex length: ' + s.length);
  const bytes = [];
  for (let i = 0; i < s.length; i += 2) {
    const b = parseInt(s.substring(i, i + 2), 16);
    if (isNaN(b)) throw new Error('Invalid hex at ' + i + ': ' + s.substring(i, i + 2));
    bytes.push(b);
  }
  return bytes;
}

function hex_encode(bytes) {
  return bytes.map(b => (b & 0xFF).toString(16).padStart(2, '0').toUpperCase()).join('');
}

/* Export */
window.ASCON = {
  hash256:  ascon_hash256,
  xof128:   ascon_xof128,
  encrypt:  ascon128a_encrypt,
  decrypt:  ascon128a_decrypt,
  hex_decode,
  hex_encode,
  /* expose internals for debugging */
  _load64: load64,
  _store64: store64,
  _pad_word: pad_word,
};
