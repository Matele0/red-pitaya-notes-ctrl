ifneq ($(shell uname -m),armv7l)
  CROSS_COMPILE ?= arm-linux-gnueabihf-
endif

CC = $(CROSS_COMPILE)gcc

CFLAGS = -O3 -march=armv7-a -mtune=cortex-a9 -mfpu=neon -mfloat-abi=hard -D_GNU_SOURCE

all: sdr-transceiver-hpsdr sdr-transceiver-hpsdr-thetis

sdr-transceiver-hpsdr: sdr-transceiver-hpsdr.c
	$(CC) $(CFLAGS) -o $@ $^ -lm -lpthread

sdr-transceiver-hpsdr-thetis: sdr-transceiver-hpsdr.c
	$(CC) $(CFLAGS) -DTHETIS -o $@ $^ -lm -lpthread

clean:
	rm -f sdr-transceiver-hpsdr sdr-transceiver-hpsdr-thetis
