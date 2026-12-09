#!/bin/bash
# Builds scroll-helper beside the plugin. Needs gcc, wayland-scanner and libwayland.
set -euo pipefail
cd "$(dirname "$0")"
xml=wlr-virtual-pointer-unstable-v1.xml
wayland-scanner client-header "$xml" vp-protocol.h
wayland-scanner private-code "$xml" vp-protocol.c
gcc -O2 -Wall -Wextra -o ../scroll-helper scroll-helper.c vp-protocol.c $(pkg-config --cflags --libs wayland-client)
echo "built $(realpath ../scroll-helper)"
