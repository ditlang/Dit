/* compiler/targets/rv32imc.ld — ESP32-C3/C6 / RISC-V rv32imc linker script (template) */
MEMORY {
  FLASH (rx)  : ORIGIN = 0x42000000, LENGTH = 512K
  RAM   (rwx) : ORIGIN = 0x3FC80000, LENGTH = 64K
}

ENTRY(dit_reset_handler)

SECTIONS {
  .text : {
    KEEP(*(.init))
    *(.text*)
    *(.rodata*)
    . = ALIGN(4);
  } > FLASH

  .data : {
    _sdata = .;
    *(.data*)
    . = ALIGN(4);
    _edata = .;
  } > RAM AT > FLASH

  .bss (NOLOAD) : {
    _sbss = .;
    *(.bss*)
    *(COMMON)
    . = ALIGN(4);
    _ebss = .;
  } > RAM

  _estack = ORIGIN(RAM) + LENGTH(RAM);
}
