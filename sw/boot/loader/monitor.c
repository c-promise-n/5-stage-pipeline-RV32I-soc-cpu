#include <stdint.h>
#include "board.h"
#include "uart.h"

#define APP_BASE 0x1000u
#define APP_LIMIT 0x7000u
#define BLOCK 512u

/* Only valid across the direct user-exit vector, never trusted on cold boot. */
static volatile uint32_t tag;

static int timed_byte(void)
{
    for (unsigned i = 0; i < 5000000u; ++i) {
        int c = uart_try_getc();
        if (c >= 0) return c;
    }
    return -1;
}

static int read_word(uint32_t *p)
{
    uint32_t value = 0;
    for (unsigned shift = 0; shift < 32; shift += 8) {
        int c = timed_byte();
        if (c < 0) return 0;
        value |= (uint32_t)c << shift;
    }
    *p = value;
    return 1;
}

/* CRC-32/ISO-HDLC on bytes read back from the application RAM. */
static uint32_t checksum(volatile uint8_t *p, uint32_t n)
{
    uint32_t crc = UINT32_MAX;
    while (n--) {
        crc ^= *p++;
        for (unsigned b=0; b<8; ++b)
            crc = (crc >> 1) ^ ((crc & 1u) ? 0xedb88320u : 0u);
    }
    return ~crc;
}

static int receive(void)
{
    uint32_t size, expected, id;
    volatile uint8_t *image = (volatile uint8_t *)APP_BASE;
    if (!read_word(&size) || !read_word(&expected) || !read_word(&id))
        goto timeout;
    if (size < 4 || size > APP_LIMIT - APP_BASE) {
        uart_puts("ERR SIZE\n");
        return 0;
    }
    uart_puts("SEND\n");
    for (uint32_t i=0; i<size; ++i) {
        int c = timed_byte();
        if (c < 0) goto timeout;
        image[i] = (uint8_t)c;
        if ((i+1)%BLOCK == 0 && i+1 < size) uart_puts("NEXT\n");
    }
    if (checksum(image, size) != expected) {
        uart_puts("ERR CRC\n");
        return 0;
    }
    tag = id;
    uart_puts("READY\n");
    return 1;
timeout:
    uart_puts("ERR TIME\n");
    return 0;
}

void monitor(uint32_t status, unsigned returned)
{
    int ready = 0;
    if (returned) {
        /* Both runtimes return via address 4. Publish the same 32 bits as
           the UART EXIT record, without stopping the next download. */
        *(volatile uint32_t *)(uintptr_t)MMIO_EXIT = status;
        uart_puts("\036EXIT ");
        uart_puthex(tag);
        uart_putc(' ');
        uart_puthex(status);
        uart_putc('\n');
    }
    uart_puts("RVBOOT1\n");
    for (;;) {
        int cmd = uart_getc();
        if (cmd == '?') {
            uart_puts("RVBOOT1\n");
        } else if (cmd == 'L') {
            ready = receive();
        } else if (cmd == 'G') {
            if (!ready) {
                uart_puts("ERR STATE\n");
                continue;
            }
            uart_puts("RUN\n");
            uart_flush();
            /* The unified RAM has no instruction cache. All stores are
               complete before this taken jump flushes the fetch pipeline. */
            __asm__ volatile ("li t0,4096\n\tjr t0" ::: "t0","memory");
            __builtin_unreachable();
        }
    }
}
