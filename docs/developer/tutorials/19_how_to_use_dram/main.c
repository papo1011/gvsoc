#include <stdint.h>
#include <stdio.h>

#define DRAM_BASE 0x80000000UL
#define NB_WORDS 32

int main(void)
{
    volatile uint32_t *dram = (volatile uint32_t *)DRAM_BASE;

    for (int i = 0; i < NB_WORDS; i++)
    {
        dram[i] = 0x12340000U + i;
    }

    for (int i = 0; i < NB_WORDS; i++)
    {
        uint32_t value = dram[i];
        uint32_t expected = 0x12340000U + i;

        if (value != expected)
        {
            printf("DRAM mismatch at word %d: expected 0x%x, got 0x%x\n",
                i, expected, value);
            return 1;
        }
    }

    printf("DRAM test passed (%d words)\n", NB_WORDS);

    return 0;
}
