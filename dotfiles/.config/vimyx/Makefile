CFLAGS = -O3 -Wall -Wextra

all: detect click

detect: detect.c

click: click.c wlr-virtual-pointer-unstable-v1.xml
	wayland-scanner client-header wlr-virtual-pointer-unstable-v1.xml virtual-pointer.h
	wayland-scanner private-code wlr-virtual-pointer-unstable-v1.xml virtual-pointer.c
	$(CC) $(CFLAGS) -o $@ click.c virtual-pointer.c -lwayland-client

.PHONY: all
