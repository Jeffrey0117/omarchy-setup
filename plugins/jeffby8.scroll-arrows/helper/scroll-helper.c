// Turns a virtual mouse wheel through wlr-virtual-pointer, one notch at a
// time. Smooth pixel scrolling was tried and was harder to read: text that
// steps and then holds still can be read between steps. Reads one number per
// line on stdin: the speed in notches per second (negative scrolls up, 0
// stops). Sleeps without waking while the speed is 0.
#define _POSIX_C_SOURCE 200809L
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include "vp-protocol.h"

#define TICK_MS 16
#define MAX_SPEED 40.0
#define NOTCH_PIXELS 15
#define NUDGE_TICKS 12

static struct zwlr_virtual_pointer_manager_v1 *manager;
static struct wl_seat *seat;

static void on_global(void *data, struct wl_registry *registry, uint32_t name, const char *interface, uint32_t version) {
  (void)data; (void)version;
  if (strcmp(interface, zwlr_virtual_pointer_manager_v1_interface.name) == 0)
    manager = wl_registry_bind(registry, name, &zwlr_virtual_pointer_manager_v1_interface, 1);
  else if (strcmp(interface, wl_seat_interface.name) == 0 && !seat)
    seat = wl_registry_bind(registry, name, &wl_seat_interface, 1);
}
static void on_global_remove(void *data, struct wl_registry *registry, uint32_t name) {
  (void)data; (void)registry; (void)name;
}
static const struct wl_registry_listener registry_listener = { on_global, on_global_remove };

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec * 1000.0 + ts.tv_nsec / 1e6;
}

static double clamp_speed(double v) {
  if (v != v) return 0;
  if (v > MAX_SPEED) return MAX_SPEED;
  if (v < -MAX_SPEED) return -MAX_SPEED;
  return v;
}

int main(void) {
  struct wl_display *display = wl_display_connect(NULL);
  if (!display) { fprintf(stderr, "scroll-helper: no wayland display\n"); return 1; }
  struct wl_registry *registry = wl_display_get_registry(display);
  wl_registry_add_listener(registry, &registry_listener, NULL);
  wl_display_roundtrip(display);
  if (!manager) { fprintf(stderr, "scroll-helper: compositor has no virtual pointer support\n"); return 1; }

  struct zwlr_virtual_pointer_v1 *pointer = zwlr_virtual_pointer_manager_v1_create_virtual_pointer(manager, seat);
  if (wl_display_roundtrip(display) < 0) { fprintf(stderr, "scroll-helper: could not create pointer\n"); return 1; }

  double speed = 0, last = now_ms(), turned = 0;
  int nudges = 0;
  char line[64];
  size_t used = 0;
  struct pollfd fds = { .fd = STDIN_FILENO, .events = POLLIN };

  for (;;) {
    int ready = poll(&fds, 1, speed != 0 ? TICK_MS : -1);
    if (ready < 0) break;
    if (ready > 0) {
      char chunk[64];
      ssize_t got = read(STDIN_FILENO, chunk, sizeof chunk);
      if (got <= 0) break;
      for (ssize_t i = 0; i < got; i++) {
        if (chunk[i] != '\n') {
          if (used < sizeof line - 1) line[used++] = chunk[i];
          continue;
        }
        line[used] = '\0';
        used = 0;
        double next = clamp_speed(strtod(line, NULL));
        // The first notch comes almost at once, leaving the compositor a moment
        // to find the window under the pointer.
        if (speed == 0 && next != 0) { last = now_ms(); nudges = NUDGE_TICKS; turned = 0.9; }
        speed = next;
      }
    }
    if (speed != 0) {
      double t = now_ms(), dt = t - last;
      if (dt >= 1) {
        last = t;
        if (dt > 100) dt = 100;
        // A zero-length move makes the compositor look again at what is under
        // the pointer, after the buttons have stepped out of its way.
        if (nudges > 0) {
          nudges--;
          zwlr_virtual_pointer_v1_motion(pointer, (uint32_t)t, 0, 0);
          zwlr_virtual_pointer_v1_frame(pointer);
        }
        turned += (speed < 0 ? -speed : speed) * dt / 1000.0;
        if (turned >= 1) {
          turned -= 1;
          int step = speed < 0 ? -1 : 1;
          zwlr_virtual_pointer_v1_axis_source(pointer, WL_POINTER_AXIS_SOURCE_WHEEL);
          zwlr_virtual_pointer_v1_axis_discrete(pointer, (uint32_t)t, WL_POINTER_AXIS_VERTICAL_SCROLL, wl_fixed_from_int(step * NOTCH_PIXELS), step);
          zwlr_virtual_pointer_v1_frame(pointer);
        }
      }
    }
    if (wl_display_flush(display) < 0) break;
  }
  zwlr_virtual_pointer_v1_destroy(pointer);
  wl_display_roundtrip(display);
  wl_display_disconnect(display);
  return 0;
}
