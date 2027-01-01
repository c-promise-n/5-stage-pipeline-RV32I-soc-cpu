/* RV32I interactive bubble sort. See sw/demo/README.md for the line protocol. */
#include "uart.h"

#define COUNT 12
static uint8_t a[COUNT], original[COUNT];
static unsigned active, pos, comparisons, swaps, changed;

static void number(unsigned value)
{
    uart_putc(' ');
    if (value >= 10)
        uart_putc('0' + value / 10);
    uart_putc('0' + value % 10);
}

/* Check order and multiplicity, including duplicate input values. */
static int verify(void)
{
    uint8_t remaining[100];
    for (unsigned i = 0; i < 100; ++i)
        remaining[i] = 0;
    for (unsigned i = 0; i < COUNT; ++i)
        ++remaining[original[i]];
    for (unsigned i = 0; i < COUNT; ++i) {
        if (a[i] > 99 || !remaining[a[i]] || (i && a[i - 1] > a[i]))
            return 0;
        --remaining[a[i]];
    }
    return 1;
}

static void report(unsigned left, unsigned exchanged)
{
    uart_puts(active ? "STEP" : (verify() ? "PASS" : "FAIL"));
    number(comparisons);
    number(swaps);
    number(left);
    number(exchanged);
    number(active);
    for (unsigned i = 0; i < COUNT; ++i)
        number(a[i]);
    uart_puts("\r\n");
}

static void load(const uint8_t *input)
{
    for (unsigned i = 0; i < COUNT; ++i)
        original[i] = a[i] = input[i];
    pos = comparisons = swaps = changed = 0;
    active = COUNT;
    report(0, 0);
}

static void step(void)
{
    if (!active) {
        report(0, 0);
        return;
    }
    unsigned left = pos, exchanged = 0;
    uint8_t x = a[left], y = a[left + 1];
    if (x > y) {
        a[left] = y;
        a[left + 1] = x;
        exchanged = changed = 1;
        ++swaps;
    }
    ++comparisons;
    if (++pos == active - 1) {
        if (!changed || --active == 1)
            active = 0;
        pos = changed = 0;
    }
    report(left, exchanged);
}

/* Commit only after checking the whole line. */
static int parse(const char *p)
{
    uint8_t input[COUNT];
    for (unsigned i = 0; i < COUNT; ++i) {
        if (*p++ != ' ')
            return 0;
        unsigned v = 0;
        while (*p >= '0' && *p <= '9') {
            v = v * 10 + (*p++ - '0');
            if (v > 99)
                return 0;
        }
        if (!v)
            return 0;
        input[i] = v;
    }
    if (*p)
        return 0;
    load(input);
    return 1;
}

int main(void)
{
    static const uint8_t demo[COUNT] = {82, 24, 67, 38, 91, 16, 53, 75, 30, 62, 45, 12};
    char line[48];
    unsigned n = 0;
    uart_puts("RV32I SORT 1\r\n");
    load(demo);
    for (;;) {
        int c = uart_getc();
        if (c != '\n' && c != '\r') {
            if (n < sizeof line)
                line[n++] = c >= 32 && c <= 126 ? (char)c : '!';
            continue;
        }
        if (!n)
            continue;
        if (n < sizeof line) {
            line[n] = 0;
            if (n == 1 && line[0] == '?')
                uart_puts("RV32I SORT 1\r\n");
            else if (n == 1 && line[0] == 'N')
                step();
            else if (n == 1 && line[0] == 'R') {
                while (active)
                    step();
            } else if (line[0] != 'L' || !parse(line + 1))
                uart_puts("ERR\r\n");
        } else {
            uart_puts("ERR\r\n");
        }
        n = 0;
    }
}
