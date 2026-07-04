# ── Toolchain prefix ─────────────────────────────────────────────────────────
# MSYS2 (mingw-w64-x86_64-riscv64-unknown-elf-toolchain) installs with prefix
# "riscv64-unknown-elf-" but targets rv32i fine with -march=rv32i.
# Override on command line if your prefix is different:
#   make RISCV_PREFIX=riscv32-unknown-elf-
#   make RISCV_PREFIX=riscv-none-elf-
RISCV_PREFIX ?= riscv64-unknown-elf-
CC      := $(RISCV_PREFIX)gcc
OBJCOPY := $(RISCV_PREFIX)objcopy
OBJDUMP := $(RISCV_PREFIX)objdump
# Windows: use 'python' instead of 'python3'
PYTHON  ?= python

CFLAGS  := -march=rv32i -mabi=ilp32 -Os -ffreestanding -nostdlib -nostartfiles \
           -Wall -Wextra -Wno-main -fno-builtin -I.
# ASFLAGS must also specify march/mabi so .S files produce elf32, not elf64
ASFLAGS := -march=rv32i -mabi=ilp32
LDFLAGS := -T linker.ld -nostdlib -Wl,--gc-sections

SRCS := crt0.S main.c uart.c ascon_hw.c
OBJS := crt0.o main.o uart.o ascon_hw.o

all: firmware.hex firmware.dump

# Explicit rule for .S so ASFLAGS are applied correctly
crt0.o: crt0.S
	$(CC) $(CFLAGS) $(ASFLAGS) -c $< -o $@

%.o: %.c
	$(CC) $(CFLAGS) -c $< -o $@

firmware.elf: $(OBJS) linker.ld
	$(CC) $(CFLAGS) $(OBJS) $(LDFLAGS) -o $@

firmware.bin: firmware.elf
	$(OBJCOPY) -O binary $< $@

firmware.hex: firmware.bin
	$(PYTHON) ../../tools/bin2hex.py $< $@

firmware.dump: firmware.elf
	$(OBJDUMP) -D $< > $@

clean:
	-del /Q *.o firmware.elf firmware.bin firmware.hex firmware.dump 2>nul
	-rm -f *.o firmware.elf firmware.bin firmware.hex firmware.dump 2>/dev/null || true

.PHONY: all clean
