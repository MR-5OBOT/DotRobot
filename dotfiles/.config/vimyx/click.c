// Clicks the mouse: click <x> <y> <desktop width> <desktop height> <button, 0 = just move there> <times>
#include <errno.h>
#include <limits.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <wayland-client.h>
#include "virtual-pointer.h"

static struct zwlr_virtual_pointer_manager_v1 *manager;

static void found(void *d, struct wl_registry *r, uint32_t id, const char *name, uint32_t v) {
  (void)d, (void)v;
  if (!strcmp(name, zwlr_virtual_pointer_manager_v1_interface.name)) manager = wl_registry_bind(r, id, &zwlr_virtual_pointer_manager_v1_interface, 1);
}
static void gone(void *d, struct wl_registry *r, uint32_t id) { (void)d, (void)r, (void)id; }
static uint32_t now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec * 1000 + t.tv_nsec / 1000000;
}

int main(int c, char **v) {
  if (c != 7) return 1;
  int arg[6];
  for (int i = 0; i < 6; i++) {
    char *end;
    errno = 0;
    long value = strtol(v[i + 1], &end, 10);
    if (errno || end == v[i + 1] || *end || value < 0 || value > INT_MAX) return 1;
    arg[i] = (int)value;
  }
  int x = arg[0], y = arg[1], w = arg[2], h = arg[3], button = arg[4], times = arg[5];
  if (x >= w || y >= h || (button != 0 && button != 272 && button != 273) || (times != 1 && times != 2)) return 1;
  struct wl_display *display = wl_display_connect(NULL);
  if (!display) return 1;
  wl_registry_add_listener(wl_display_get_registry(display), &(struct wl_registry_listener){found, gone}, NULL);
  if (wl_display_roundtrip(display) < 0 || !manager) return 1;
  struct zwlr_virtual_pointer_v1 *p = zwlr_virtual_pointer_manager_v1_create_virtual_pointer(manager, NULL);
  if (!p) return 1;
  zwlr_virtual_pointer_v1_motion_absolute(p, now(), x, y, w, h);
  int steps = button ? 2 * times : 0; // press, release, press, release...
  for (;; steps--) {
    zwlr_virtual_pointer_v1_frame(p);
    if (wl_display_roundtrip(display) < 0) return 1;
    if (!steps) return 0;
    nanosleep(&(struct timespec){0, steps % 2 ? 12000000 : 30000000}, NULL); // time for the app to notice
    zwlr_virtual_pointer_v1_button(p, now(), button, steps % 2 == 0);
  }
}
