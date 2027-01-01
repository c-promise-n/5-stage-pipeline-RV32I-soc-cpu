#include <stdio.h>
#include <stdarg.h>
#include <stdint.h>
#include "uart.h"

static int saved = -1;

int getchar(void)
{
    if (saved < 0) return uart_getc();
    int c = saved;
    saved = -1;
    return c;
}

int putchar(int c)
{
    uart_putc((char)c);
    return (unsigned char)c;
}

int puts(const char *s)
{
    uart_puts(s);
    return putchar('\n');
}

static int output(int ch, int n)
{
    for (int i = 0; i < n; ++i) putchar(ch);
    return n > 0 ? n : 0;
}

int printf(const char *fmt, ...)
{
    va_list ap;
    va_start(ap, fmt);
    int count = 0;
    while (*fmt) {
        if (*fmt != '%') { putchar(*fmt++); ++count; continue; }
        ++fmt;
        int zero = *fmt == '0', width = 0;
        while (*fmt >= '0' && *fmt <= '9') {
            width = width * 10 + *fmt++ - '0';
            if (width > 255) goto bad;
        }
        char spec = *fmt++;
        if (spec == '%' || spec == 'c') {
            putchar(spec == '%' ? '%' : va_arg(ap, int)); ++count;
        } else if (spec == 's') {
            const char *s = va_arg(ap, const char *);
            while (*s) { putchar(*s++); ++count; }
        } else {
            int sign = spec == 'd' || spec == 'i';
            if (!sign && spec != 'u' && spec != 'x' && spec != 'X') goto bad;
            unsigned base = spec == 'x' || spec == 'X' ? 16 : 10;
            const char *digits = spec == 'X' ? "0123456789ABCDEF" : "0123456789abcdef";
            unsigned value = sign ? (unsigned)va_arg(ap,int) : va_arg(ap,unsigned);
            int neg = sign && (value >> 31);
            if (neg) value = 0u - value;
            char buf[10];
            int n = 0;
            do { buf[n++] = digits[value % base]; value /= base; } while (value);
            int pad = width - n - neg;
            if (!zero) count += output(' ', pad);
            if (neg) { putchar('-'); ++count; }
            if (zero) count += output('0', pad);
            count += n;
            while (n) putchar(buf[--n]);
        }
    }
    va_end(ap);
    return count;
bad:
    uart_puts("[unsupported printf format]");
    va_end(ap);
    return -1;
}

static int space(int c) { return c == ' ' || (c >= 9 && c <= 13); }

int scanf(const char *fmt, ...)
{
    int count = 0;
    va_list ap;
    va_start(ap, fmt);
    while (*fmt) {
        int c = getchar();
        if (space(*fmt)) {
            while (space(c)) c = getchar();
            saved = c; ++fmt; continue;
        }
        if (*fmt++ != '%') {
            if (c != fmt[-1]) { saved = c; break; }
            continue;
        }
        int width = 0;
        while (*fmt >= '0' && *fmt <= '9') {
            width = width * 10 + *fmt++ - '0';
            if (width > 255) goto done;
        }
        char spec = *fmt++;
        if (spec == 'c') {
            *va_arg(ap, char *) = (char)c;
        } else if (spec == 's' && width) {
            char *p = va_arg(ap, char *);
            while (space(c)) c = getchar();
            while (width-- && !space(c)) {
                *p++ = (char)c;
                if (width == 0) break;
                c = getchar();
            }
            if (space(c)) saved = c;
            *p = 0;
        } else if (spec == 'd' || spec == 'u' || spec == 'x') {
            while (space(c)) c = getchar();
            int neg = c == '-';
            if (neg || c == '+') c = getchar();
            unsigned value = 0, base = spec == 'x' ? 16 : 10;
            int n = 0;
            for (;;) {
                unsigned digit = c >= '0' && c <= '9' ? c-'0' :
                    c >= 'a' && c <= 'f' ? c-'a'+10 :
                    c >= 'A' && c <= 'F' ? c-'A'+10 : 16;
                if (digit >= base) { saved = c; break; }
                value = value * base + digit;
                if (++n == width) break;
                c = getchar();
            }
            if (n == 0) break;
            if (neg) value = 0u - value;
            if (spec == 'd') *va_arg(ap,int *) = (int)value;
            else *va_arg(ap,unsigned *) = value;
        } else {
            uart_puts("[unsupported scanf format; use %31s for char[32]]");
            break;
        }
        ++count;
    }
done:
    va_end(ap);
    return count;
}
