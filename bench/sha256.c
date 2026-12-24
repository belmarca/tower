/* SHA-256 of n buffers of 64 KiB in a row: 32-bit arithmetic, bitwise
   operations, and reading bytes. Prints the digest as eight decimal numbers. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#define BUFFER_SIZE 65536

static const uint32_t round_constants[64] = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
};

static uint32_t rotate_right(uint32_t x, int n)
{
    return x >> n | x << (32 - n);
}

/* The four mixing functions of the standard. */
static uint32_t big_sigma_0(uint32_t x) { return rotate_right(x, 2) ^ rotate_right(x, 13) ^ rotate_right(x, 22); }
static uint32_t big_sigma_1(uint32_t x) { return rotate_right(x, 6) ^ rotate_right(x, 11) ^ rotate_right(x, 25); }
static uint32_t small_sigma_0(uint32_t x) { return rotate_right(x, 7) ^ rotate_right(x, 18) ^ x >> 3; }
static uint32_t small_sigma_1(uint32_t x) { return rotate_right(x, 17) ^ rotate_right(x, 19) ^ x >> 10; }

static uint32_t choose(uint32_t x, uint32_t y, uint32_t z) { return z ^ (x & (y ^ z)); }
static uint32_t majority(uint32_t x, uint32_t y, uint32_t z) { return (x & y) | (z & (x | y)); }

static uint32_t big_endian_32(const uint8_t *bytes)
{
    return (uint32_t)bytes[0] << 24 | (uint32_t)bytes[1] << 16
         | (uint32_t)bytes[2] << 8 | (uint32_t)bytes[3];
}

/* Mix a 64 byte block into the eight words of `state`. */
static void hash_block(uint32_t state[8], const uint8_t *block)
{
    uint32_t w[64];
    for (int i = 0; i < 16; i++)
        w[i] = big_endian_32(block + 4 * i);
    for (int i = 16; i < 64; i++)
        w[i] = w[i - 16] + small_sigma_0(w[i - 15]) + w[i - 7] + small_sigma_1(w[i - 2]);

    uint32_t a = state[0], b = state[1], c = state[2], d = state[3];
    uint32_t e = state[4], f = state[5], g = state[6], h = state[7];
    for (int i = 0; i < 64; i++) {
        uint32_t t1 = h + big_sigma_1(e) + choose(e, f, g) + round_constants[i] + w[i];
        uint32_t t2 = big_sigma_0(a) + majority(a, b, c);
        h = g;
        g = f;
        f = e;
        e = d + t1;
        d = c;
        c = b;
        b = a;
        a = t1 + t2;
    }
    state[0] += a;
    state[1] += b;
    state[2] += c;
    state[3] += d;
    state[4] += e;
    state[5] += f;
    state[6] += g;
    state[7] += h;
}

static void hash_blocks(uint32_t state[8], const uint8_t *bytes, long n)
{
    for (long start = 0; start < n; start += 64)
        hash_block(state, bytes + start);
}

int main(int argc, char **argv)
{
    long n = argc > 1 ? atol(argv[1]) : 1500;
    uint32_t state[8] = {
        0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
        0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
    };

    static uint8_t bytes[BUFFER_SIZE];
    for (long i = 0; i < BUFFER_SIZE; i++)
        bytes[i] = i ^ i >> 8;
    for (long i = 0; i < n; i++)
        hash_blocks(state, bytes, BUFFER_SIZE);

    /* The block that ends a message whose length is a multiple of 64. */
    uint8_t final[64] = { 128 };
    uint64_t bits = (uint64_t)n * BUFFER_SIZE * 8;
    for (int i = 63; i >= 56; i--, bits >>= 8)
        final[i] = bits;
    hash_blocks(state, final, sizeof final);

    for (int i = 0; i < 8; i++)
        printf("%lu\n", (unsigned long)state[i]);
    return 0;
}
