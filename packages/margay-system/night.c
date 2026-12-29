/* margay-night: makes the screens warmer, without a flash when the strength changes.
     margay-night KELVIN [SECONDS [FROM]]   glide there (6500: normal colours, and then it ends). One already running does it, from where it is
     margay-night quit                      normal colours at once
     margay-night tell KELVIN ...           only when one is running; ends with 1 if not
   margay-tune decides when (Settings > Screens). A second program could not take over the screens' colours without a moment of
   normal ones, so there is only one, and it listens on a socket. */
#define _GNU_SOURCE
#include <errno.h>
#include <math.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>

#define NORMAL 6500.

/* the protocol wlr-gamma-control-unstable-v1, as wayland-scanner would write it */
static const struct wl_interface control_interface;
static const struct wl_interface *no_types[] = { NULL }, *get_types[] = { &control_interface, &wl_output_interface };
static const struct wl_message manager_requests[] = { { "get_gamma_control", "no", get_types }, { "destroy", "", no_types } };
static const struct wl_interface manager_interface = { "zwlr_gamma_control_manager_v1", 1, 2, manager_requests, 0, NULL };
static const struct wl_message control_requests[] = { { "set_gamma", "h", no_types }, { "destroy", "", no_types } };
static const struct wl_message control_events[] = { { "gamma_size", "u", no_types }, { "failed", "", no_types } };
static const struct wl_interface control_interface = { "zwlr_gamma_control_v1", 1, 2, control_requests, 2, control_events };

struct screen { uint32_t name, size; struct wl_output *output; struct wl_proxy *control; struct screen *next; };
static struct screen *screens;
static struct wl_proxy *manager;
static struct wl_display *display;
static double now_k = NORMAL, from_k = NORMAL, to_k = NORMAL, began, lasts;

static double seconds(void) { struct timespec t; clock_gettime(CLOCK_BOOTTIME, &t); return t.tv_sec + t.tv_nsec / 1e9; } /* goes on while the computer sleeps */

static void white(double k, double *rgb) { /* the colour of a black body, a well-known approximation (Tanner Helland), normal colours at 6500 */
    double t = k / 100; if (k >= NORMAL) { rgb[0] = rgb[1] = rgb[2] = 1; return; }
    double g = 99.4708025861 * log(t) - 161.1195681661, b = t <= 19 ? 0 : 138.5177312231 * log(t - 10) - 305.0447927307;
    double g0 = 99.4708025861 * log(65) - 161.1195681661, b0 = 138.5177312231 * log(55) - 305.0447927307;
    rgb[0] = 1; rgb[1] = fmax(0, fmin(1, g / g0)); rgb[2] = fmax(0, fmin(1, b / b0));
}

static void paint(struct screen *s) {
    if (!s->control || !s->size) return;
    double rgb[3]; white(now_k, rgb);
    size_t bytes = s->size * 3 * sizeof(uint16_t); int fd = memfd_create("gamma", MFD_CLOEXEC);
    if (fd < 0 || ftruncate(fd, bytes) < 0) { if (fd >= 0) close(fd); return; }
    uint16_t *table = mmap(NULL, bytes, PROT_WRITE, MAP_SHARED, fd, 0);
    if (table != MAP_FAILED) {
        for (int c = 0; c < 3; c++) for (uint32_t i = 0; i < s->size; i++) table[c * s->size + i] = 65535. * i / (s->size - 1) * rgb[c] + .5;
        munmap(table, bytes);
        wl_proxy_marshal_flags(s->control, 0, NULL, 1, 0, fd);
    }
    close(fd);
}
static void paint_all(void) { for (struct screen *s = screens; s; s = s->next) paint(s); }

static void drop(struct screen *s) { if (s->control) wl_proxy_marshal_flags(s->control, 1, NULL, 1, WL_MARSHAL_FLAG_DESTROY); s->control = NULL; }
static void on_size(void *d, struct wl_proxy *p, uint32_t size) { (void)p; struct screen *s = d; if (size > 1) { s->size = size; paint(s); } }
static void on_failed(void *d, struct wl_proxy *p) { (void)p; drop(d); } /* no colour tables on this screen, or another program has them */
static void (*const listener[])(void) = { (void (*)(void))on_size, (void (*)(void))on_failed };

static void take(struct screen *s) {
    if (!manager || s->control) return;
    s->control = wl_proxy_marshal_flags(manager, 0, &control_interface, 1, 0, NULL, s->output);
    wl_proxy_add_listener(s->control, (void (**)(void))listener, s);
}
static void added(void *d, struct wl_registry *r, uint32_t name, const char *what, uint32_t version) {
    (void)d; (void)version;
    if (!strcmp(what, "zwlr_gamma_control_manager_v1")) {
        manager = wl_registry_bind(r, name, &manager_interface, 1);
        for (struct screen *s = screens; s; s = s->next) take(s);
    } else if (!strcmp(what, "wl_output")) {
        struct screen *s = calloc(1, sizeof *s); if (!s) exit(1);
        s->name = name; s->output = wl_registry_bind(r, name, &wl_output_interface, 1); s->next = screens; screens = s; take(s);
    }
}
static void removed(void *d, struct wl_registry *r, uint32_t name) {
    (void)d; (void)r;
    for (struct screen **p = &screens; *p; p = &(*p)->next) if ((*p)->name == name) { struct screen *s = *p; *p = s->next; drop(s); wl_output_destroy(s->output); free(s); return; }
}
static const struct wl_registry_listener registry_listener = { added, removed };

static void aim(double k, double in, double from) { from_k = from >= 1000 ? fmin(NORMAL, from) : now_k; to_k = fmax(1000, fmin(NORMAL, k)); began = seconds(); lasts = fmax(0, in); }
static int step(void) { /* where the glide is now. Returns after how many milliseconds to look again, or -1 */
    double t = lasts > 0 ? (seconds() - began) / lasts : 1, k = t >= 1 ? to_k : from_k + (to_k - from_k) * t;
    if (k != now_k) { now_k = k; paint_all(); }
    if (t >= 1) return -1;
    return fmax(16, fmin(10000, 1000 * lasts * 5 / fmax(5, fabs(to_k - from_k)))); /* in steps of 5 K: too small to see */
}

int main(int n, char **a) {
    int tell = n > 1 && !strcmp(a[1], "tell"); if (tell) { n--; a++; }
    double want = 0, in = 0, from = 0; int quit = n > 1 && !strcmp(a[1], "quit");
    if (n < 2 || (!quit && (want = atof(a[1])) < 1000)) { fprintf(stderr, "margay-night [tell] KELVIN [SECONDS [FROM]] | quit\n"); return 2; }
    if (n > 2) in = atof(a[2]);
    if (n > 3) from = atof(a[3]);
    const char *run = getenv("XDG_RUNTIME_DIR"), *screen = getenv("WAYLAND_DISPLAY"); if (!run || !screen) return 1;
    struct sockaddr_un at = { .sun_family = AF_UNIX }; const char *last = strrchr(screen, '/');
    snprintf(at.sun_path, sizeof at.sun_path, "%s/margay-night-%s", run, last ? last + 1 : screen);
    char say[64]; snprintf(say, sizeof say, "%.0f %.1f %.0f", quit ? -1 : want, in, from);
    int s = socket(AF_UNIX, SOCK_DGRAM | SOCK_CLOEXEC, 0);
    if (sendto(s, say, strlen(say), 0, (struct sockaddr *)&at, sizeof at) > 0) return 0; /* the one that is running does it */
    if (tell) return 1;
    if (quit || (want >= NORMAL && (from < 1000 || from >= NORMAL || in <= 0))) return 0;
    unlink(at.sun_path); if (bind(s, (struct sockaddr *)&at, sizeof at) < 0) { perror("margay-night"); return 1; }
    if (!(display = wl_display_connect(NULL))) { unlink(at.sun_path); return 1; }
    wl_registry_add_listener(wl_display_get_registry(display), &registry_listener, NULL);
    wl_display_roundtrip(display); if (!manager) { fprintf(stderr, "margay-night: this desktop can't change the colours\n"); unlink(at.sun_path); return 1; }
    aim(want, in, from);
    struct pollfd wait[2] = { { wl_display_get_fd(display), POLLIN, 0 }, { s, POLLIN, 0 } };
    for (;;) {
        int again = step();
        if (again < 0 && now_k >= NORMAL) break; /* nothing left to do: the desktop puts its own colours back */
        while (wl_display_prepare_read(display) != 0) wl_display_dispatch_pending(display);
        wl_display_flush(display);
        if (poll(wait, 2, again) < 0 && errno != EINTR) break;
        if (wait[0].revents & POLLIN) wl_display_read_events(display); else wl_display_cancel_read(display);
        if ((wait[0].revents & (POLLERR | POLLHUP)) || wl_display_dispatch_pending(display) < 0) break; /* the desktop ended */
        if (wait[1].revents & POLLIN) {
            char b[64]; ssize_t got = recv(s, b, sizeof b - 1, MSG_DONTWAIT); double k, t = 0, f = 0;
            if (got > 0) { b[got] = 0; if (sscanf(b, "%lf %lf %lf", &k, &t, &f) >= 1) { if (k < 0) break; aim(k, t, f); } }
        }
    }
    unlink(at.sun_path); wl_display_disconnect(display); return 0;
}
