#include "uart.h"

/* 每次启动后故意改写，复位后可验证 .data 恢复和 .bss 清零。 */
static volatile uint32_t data_probe = 0x13579bdfu;
static volatile uint32_t bss_probe;

int main(void)
{
    if (data_probe != 0x13579bdfu || bss_probe != 0) {
        uart_puts("RAM FAIL\r\n");
        return 1;
    }
    bss_probe = data_probe;
    data_probe = ~bss_probe;
    if (bss_probe != 0x13579bdfu || data_probe != 0xeca86420u) {
        uart_puts("RAM FAIL\r\n");
        return 2;
    }

    uart_puts("RV32I RAM OK\r\nEcho ready\r\n");
    for (;;)
        uart_putc((char)uart_getc());
}
