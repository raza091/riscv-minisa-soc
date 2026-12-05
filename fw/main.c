#include <stdint.h>
#define SA_BASE   0x30000000u
#define SA_CTRL   (*(volatile uint32_t*)(SA_BASE+0x00))
#define SA_STATUS (*(volatile uint32_t*)(SA_BASE+0x04))
#define SA_B(r)   (*(volatile uint32_t*)(SA_BASE+0x10+((r)<<2)))
#define SA_A(r)   (*(volatile uint32_t*)(SA_BASE+0x20+((r)<<2)))
#define SA_C(k)   (*(volatile uint32_t*)(SA_BASE+0x40+((k)<<2)))
#define UART_TX   (*(volatile uint32_t*)0x10000000u)
#define UART_ST   (*(volatile uint32_t*)0x10000004u)
#define RESULT    ((volatile uint32_t*)0x00000400u)
#define FLAG      (*(volatile uint32_t*)0x00000500u)
#define SPI_CFG (*(volatile uint32_t*)0x50000000u)
#define SPI_TX  (*(volatile uint32_t*)0x50000004u)
#define SPI_RX  (*(volatile uint32_t*)0x50000008u)
#define SPI_ST  (*(volatile uint32_t*)0x5000000Cu)
#define I2C_CMD (*(volatile uint32_t*)0x60000000u)
#define I2C_AD  (*(volatile uint32_t*)0x60000004u)
#define I2C_TX  (*(volatile uint32_t*)0x60000008u)
#define I2C_RX  (*(volatile uint32_t*)0x6000000Cu)
#define I2C_ST  (*(volatile uint32_t*)0x60000010u)
#define ETH_DAT (*(volatile uint32_t*)0x70000000u)
#define ETH_CT  (*(volatile uint32_t*)0x70000004u)
#define PRES    ((volatile uint32_t*)0x00000540u)

static void uart_putc(unsigned char c){ while(UART_ST & 1u); UART_TX = c; }

int main(void){
    SA_A(0)=0x04030201u; SA_A(1)=0x08070605u; SA_A(2)=0x0c0b0a09u; SA_A(3)=0x100f0e0du;
    SA_B(0)=0x00000101u; SA_B(1)=0x00010100u; SA_B(2)=0x01010000u; SA_B(3)=0x01000001u;
    SA_CTRL = 1u;                          // start MiniSA
    while(!(SA_STATUS & 0x2u)) ;           // poll done
    for(int k=0;k<16;k++) RESULT[k] = SA_C(k);   // read C -> RAM
    FLAG = 0x00C0FFEEu;                     // signal TB

    /* ---- SPI loopback (mode0): send 0xA5, expect 0xA5 back ---- */
    SPI_CFG = 0x0u; SPI_TX = 0xA5u; while(SPI_ST & 1u);
    PRES[0] = SPI_RX;

    /* ---- I2C: write 0x37 to dev 0x50, then read (slave returns 0xC3) ---- */
    I2C_AD = (0x50u<<1)|0u; I2C_CMD = 0x01u; while(I2C_ST&1u);
    uint32_t aw = (I2C_ST>>1)&1u;
    I2C_TX = 0x37u; I2C_CMD = 0x02u; while(I2C_ST&1u);
    I2C_CMD = 0x10u; while(I2C_ST&1u);
    I2C_AD = (0x50u<<1)|1u; I2C_CMD = 0x01u; while(I2C_ST&1u);
    I2C_CMD = 0x08u; while(I2C_ST&1u);
    uint32_t rb = I2C_RX; I2C_CMD = 0x10u; while(I2C_ST&1u);
    PRES[1] = (aw<<8) | (rb & 0xffu);

    /* ---- Ethernet: queue DE AD BE EF and send (TB captures+checks frame) ---- */
    ETH_CT = 0x1u; ETH_DAT=0xDEu; ETH_DAT=0xADu; ETH_DAT=0xBEu; ETH_DAT=0xEFu;
    ETH_CT = 0x2u;
    PRES[2] = 0x000000E7u;                  // "peripherals triggered" marker
    for(int k=0;k<16;k++){                   // stream C over UART (LE)
        uint32_t v = RESULT[k];
        uart_putc(v & 0xffu);
        uart_putc((v>>8)  & 0xffu);
        uart_putc((v>>16) & 0xffu);
        uart_putc((v>>24) & 0xffu);
    }
    return 0;
}
