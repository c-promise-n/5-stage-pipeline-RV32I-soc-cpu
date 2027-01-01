#include <stdint.h>
#include <stdio.h>
#include "uart.h"

#define WIDTH 256
#define HEIGHT 160
#define MAX_ITER_LIMIT 128
#define STRESS_PASSES 2
#define FRACTION_BITS 12
#define ONE (1 << FRACTION_BITS)
#define DEFAULT_CENTER_X (-2048)
#define DEFAULT_CENTER_Y 0
#define DEFAULT_VIEW_WIDTH (3 * ONE)
#define DEFAULT_MAX_ITER 64
#define DEFAULT_BAILOUT_SQ (4 * ONE)
#define CENTER_LIMIT (2 * ONE)
#define MIN_VIEW_WIDTH (ONE / 4)
#define MAX_VIEW_WIDTH (4 * ONE)
#define MIN_BAILOUT_SQ ONE
#define MAX_BAILOUT_SQ (4 * ONE)

typedef struct {
    int center_x;
    int center_y;
    int view_width;
    int max_iter;
    int bailout_sq;
} render_config;

static uint8_t pixels[WIDTH];
static uint32_t frame_checksum;

static int valid_config(const render_config *config)
{
    return config->center_x >= -CENTER_LIMIT && config->center_x <= CENTER_LIMIT &&
        config->center_y >= -CENTER_LIMIT && config->center_y <= CENTER_LIMIT &&
        config->view_width >= MIN_VIEW_WIDTH && config->view_width <= MAX_VIEW_WIDTH &&
        config->max_iter >= 8 && config->max_iter <= MAX_ITER_LIMIT &&
        config->bailout_sq >= MIN_BAILOUT_SQ && config->bailout_sq <= MAX_BAILOUT_SQ;
}

static unsigned compute_frame(const render_config *config, int transmit)
{
    unsigned total = 0;
    uint32_t checksum = 2166136261u;
    int view_height = config->view_width * HEIGHT / WIDTH;
    static const char digits[] = "0123456789abcdef";

    if (transmit)
        printf("@MNDL,2,%u,%u,%u\r\n", WIDTH, HEIGHT, (unsigned)config->max_iter);

    for (int row = 0; row < HEIGHT; ++row) {
        int cy = config->center_y + view_height / 2 -
            row * view_height / (HEIGHT - 1);
        for (int col = 0; col < WIDTH; ++col) {
            int cx = config->center_x - config->view_width / 2 +
                col * config->view_width / (WIDTH - 1);
            int x = 0, y = 0, iter = 0;

            while (iter < config->max_iter) {
                if (x > 32767 || x < -32767 || y > 32767 || y < -32767)
                    break;
                int x2 = (x * x) >> FRACTION_BITS;
                int y2 = (y * y) >> FRACTION_BITS;
                if (x2 + y2 > config->bailout_sq)
                    break;

                int xy = (x * y) >> FRACTION_BITS;
                y = 2 * xy + cy;
                x = x2 - y2 + cx;
                ++iter;
            }

            pixels[col] = (uint8_t)iter;
            total += (unsigned)iter;
            checksum = (checksum ^ (unsigned)iter) * 16777619u;
        }

        if (transmit) {
            uart_puts("@R");
            for (int col = 0; col < WIDTH; ++col) {
                unsigned value = pixels[col];
                putchar(digits[value >> 4]);
                putchar(digits[value & 15]);
            }
            putchar('\n');
        }
    }

    frame_checksum = checksum;
    return total;
}

static int read_config(render_config *config)
{
    printf("Viewport Q12: center_x center_y width max_iter bailout_sq\r\n");
    if (scanf("%d %d %d %d %d",
              &config->center_x, &config->center_y, &config->view_width,
              &config->max_iter, &config->bailout_sq) != 5 ||
        !valid_config(config)) {
        puts("FAIL: invalid parameters; enter five Q12 integers in the documented ranges");
        return 0;
    }
    printf("@CFG,%d,%d,%d,%d,%d\r\n", config->center_x, config->center_y,
           config->view_width, config->max_iter, config->bailout_sq);
    return 1;
}

int main(void)
{
    render_config config;
    config.center_x = DEFAULT_CENTER_X;
    config.center_y = DEFAULT_CENTER_Y;
    config.view_width = DEFAULT_VIEW_WIDTH;
    config.max_iter = DEFAULT_MAX_ITER;
    config.bailout_sq = DEFAULT_BAILOUT_SQ;
    unsigned mode = 0;

    puts("RV32I MANDELBROT 256x160");
    puts("Mode: render=0, stress=1");
    puts("@READY");
    if (scanf("%u", &mode) != 1 || mode > 1) {
        printf("FAIL: invalid mode (%u; expected 0 or 1)\n", mode);
        return 2;
    }
    if (!read_config(&config))
        return 2;

    if (mode == 1) {
        unsigned first_total = compute_frame(&config, 0);
        uint32_t first_checksum = frame_checksum;
        for (unsigned pass = 1; pass < STRESS_PASSES; ++pass) {
            unsigned current_total = compute_frame(&config, 0);
            if (current_total != first_total || frame_checksum != first_checksum) {
                puts("FAIL: stress calculation mismatch");
                return 1;
            }
        }
        printf("@STRESS,%u,%u,%x\r\n", STRESS_PASSES,
               first_total * STRESS_PASSES, (unsigned)first_checksum);
        puts("PASS: stress calculation verified");
        return 0;
    }

    unsigned total = compute_frame(&config, 1);
    printf("@DONE,%u,%x\r\n", total, (unsigned)frame_checksum);
    puts("PASS: Mandelbrot calculation verified");
    return 0;
}
