/* margay-privacy-watch: tells the bar which programs use a microphone, a camera or the screen, one line of JSON for each change.
   PipeWire says who is connected to what; cameras opened without it are found through their device files. It sleeps in between.
     margay-privacy-watch       for the bar          margay-privacy-watch who   prints it once, for margay-privacy
   Listening to the loudspeakers is not a microphone, so that shows nothing. */
#define _GNU_SOURCE
#include <ctype.h>
#include <dirent.h>
#include <pipewire/pipewire.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/inotify.h>
#include <unistd.h>

struct thing { uint32_t id, from, to; char class[48], role[24], name[80]; struct thing *next; }; /* a program or device (class), or a connection between two (from, to) */
static struct thing *all;
static struct pw_main_loop *loop;
static struct pw_registry *registry;
static struct spa_source *timer;
static int once, notes;
static const char *dev = "/dev";

static int video(const char *n) { return !strncmp(n, "video", 5) && isdigit((unsigned char)n[5]); }
static struct thing *find(uint32_t id) { for (struct thing *t = all; t; t = t->next) if (t->id == id) return t; return NULL; }
static void clean(char *s) { for (; *s; s++) if (*s == '"' || *s == '\\' || *s == '<' || *s == '&' || (unsigned char)*s < 32) *s = ' '; }
static void add(char *list, size_t size, const char *name) { /* "a, b", every name once */
    if (strstr(list, name) || strlen(list) + strlen(name) + 3 > size) return;
    if (list[0]) strcat(list, ", ");
    strcat(list, name);
}

static void files(char *out, size_t size) { /* own programs that hold a camera open themselves */
    DIR *p = opendir("/proc"); struct dirent *e, *g; size_t len = strlen(dev);
    while (p && (e = readdir(p))) {
        if (!isdigit((unsigned char)e->d_name[0])) continue;
        char path[300], file[600], to[600], name[80] = ""; snprintf(path, sizeof path, "/proc/%s/fd", e->d_name); DIR *f = opendir(path); int hit = 0;
        while (f && !hit && (g = readdir(f))) {
            snprintf(file, sizeof file, "%s/%s", path, g->d_name); ssize_t n = readlink(file, to, sizeof to - 1); if (n <= 0) continue;
            to[n] = 0; hit = !strncmp(to, dev, len) && to[len] == '/' && video(to + len + 1);
        }
        if (f) closedir(f);
        if (!hit) continue;
        snprintf(path, sizeof path, "/proc/%s/comm", e->d_name); FILE *c = fopen(path, "r"); if (c) { if (!fgets(name, sizeof name, c)) name[0] = 0; fclose(c); }
        name[strcspn(name, "\n")] = 0; clean(name);
        if (name[0] && strcmp(name, "wireplumber") && strcmp(name, "pipewire")) add(out, size, name); /* these two only pass it on */
    }
    if (p) closedir(p);
}

static void report(void *data, uint64_t n) {
    static char last[1400] = "?"; char mic[300] = "", cam[300] = "", scr[300] = "", ids[200] = "", now[1400]; (void)data; (void)n;
    files(cam, sizeof cam);
    for (struct thing *l = all; l; l = l->next) {
        struct thing *a = l->to ? find(l->from) : NULL, *b = l->to ? find(l->to) : NULL; if (!a || !b) continue;
        if (!strcmp(b->class, "Stream/Input/Audio") && !strncmp(a->class, "Audio/Source", 12)) add(mic, sizeof mic, b->name);
        if (!strcmp(b->class, "Stream/Input/Video")) {
            if (!strcmp(a->role, "Camera")) add(cam, sizeof cam, b->name);
            else { char id[16]; snprintf(id, sizeof id, "%u", b->id); add(scr, sizeof scr, b->name); add(ids, sizeof ids, id); }
        }
    }
    if (once) { printf("{\"mic\": \"%s\", \"camera\": \"%s\", \"screen\": \"%s\", \"streams\": [%s]}\n", mic, cam, scr, ids); pw_main_loop_quit(loop); return; }
    if (!mic[0] && !cam[0] && !scr[0]) snprintf(now, sizeof now, "{\"text\": \"\"}");
    else snprintf(now, sizeof now, "{\"text\": \"%s%s%s%s%s\", \"class\": \"on\", \"tooltip\": \"%s%s%s%s%s%s%s%s\"}", mic[0] ? "\\uf130" : "", mic[0] && (cam[0] || scr[0]) ? "  " : "", cam[0] ? "\\uf03d" : "", cam[0] && scr[0] ? "  " : "", scr[0] ? "\\uf108" : "",
                  mic[0] ? "Microphone: " : "", mic, mic[0] && (cam[0] || scr[0]) ? "\\n" : "", cam[0] ? "Camera: " : "", cam, cam[0] && scr[0] ? "\\n" : "", scr[0] ? "Screen: " : "", scr);
    if (!strcmp(now, last)) return;
    strcpy(last, now); puts(now); if (fflush(stdout)) pw_main_loop_quit(loop); /* the bar is gone */
}

static void soon(void) { struct timespec t = {0, 300 * 1000000}; pw_loop_update_timer(pw_main_loop_get_loop(loop), timer, &t, NULL, false); } /* many only look for a moment */

static void appeared(void *data, uint32_t id, uint32_t permissions, const char *type, uint32_t version, const struct spa_dict *p) {
    (void)data; (void)permissions; (void)version; int link = !strcmp(type, PW_TYPE_INTERFACE_Link); if (!p || (!link && strcmp(type, PW_TYPE_INTERFACE_Node))) return;
    struct thing *t = calloc(1, sizeof *t); const char *s; if (!t) return;
    t->id = id; t->next = all; all = t;
    if (link) { t->from = (s = spa_dict_lookup(p, PW_KEY_LINK_OUTPUT_NODE)) ? strtoul(s, 0, 10) : 0; t->to = (s = spa_dict_lookup(p, PW_KEY_LINK_INPUT_NODE)) ? strtoul(s, 0, 10) : 0; soon(); return; }
    if ((s = spa_dict_lookup(p, PW_KEY_MEDIA_CLASS))) snprintf(t->class, sizeof t->class, "%s", s);
    if ((s = spa_dict_lookup(p, PW_KEY_MEDIA_ROLE))) snprintf(t->role, sizeof t->role, "%s", s);
    s = spa_dict_lookup(p, PW_KEY_APP_NAME); if (!s) s = spa_dict_lookup(p, PW_KEY_NODE_NAME);
    snprintf(t->name, sizeof t->name, "%s", s ? s : "a program"); clean(t->name);
}

static void gone(void *data, uint32_t id) { (void)data; for (struct thing **t = &all; *t; t = &(*t)->next) if ((*t)->id == id) { struct thing *x = *t; *t = x->next; free(x); soon(); return; } }
static void broken(void *data, uint32_t id, int seq, int res, const char *m) { (void)data; (void)seq; (void)m; if (id == PW_ID_CORE && res == -EPIPE) exit(1); } /* the sound system restarted: the bar starts this again */
static void ready(void *data, uint32_t id, int seq) { (void)data; (void)id; (void)seq; if (once) report(NULL, 0); }

static void watch(void) { DIR *d = opendir(dev); struct dirent *e; char p[400]; while (d && (e = readdir(d))) if (video(e->d_name)) { snprintf(p, sizeof p, "%s/%s", dev, e->d_name); inotify_add_watch(notes, p, IN_OPEN | IN_CLOSE); } if (d) closedir(d); }
static void opened(void *data, int fd, uint32_t mask) { char b[8192]; (void)data; (void)mask; if (read(fd, b, sizeof b) > 0) { watch(); soon(); } }

int main(int c, char **v) {
    static const struct pw_registry_events re = {PW_VERSION_REGISTRY_EVENTS, .global = appeared, .global_remove = gone}; static const struct pw_core_events ce = {PW_VERSION_CORE_EVENTS, .error = broken, .done = ready}; struct spa_hook rh, ch;
    once = c > 1 && !strcmp(v[1], "who"); if (getenv("MARGAY_CAMERA_DEV")) dev = getenv("MARGAY_CAMERA_DEV"); /* for tests */
    pw_init(NULL, NULL); loop = pw_main_loop_new(NULL); struct pw_loop *l = pw_main_loop_get_loop(loop); timer = pw_loop_add_timer(l, report, NULL);
    struct pw_core *core = pw_context_connect(pw_context_new(l, NULL, 0), NULL, 0); /* without a sound system only the device files are watched */
    if (core) { spa_zero(rh); spa_zero(ch); pw_core_add_listener(core, &ch, &ce, NULL); registry = pw_core_get_registry(core, PW_VERSION_REGISTRY, 0); pw_registry_add_listener(registry, &rh, &re, NULL); if (once) pw_core_sync(core, PW_ID_CORE, 0); }
    if (once) { if (!core) { report(NULL, 0); return 0; } }
    else { notes = inotify_init1(IN_CLOEXEC); inotify_add_watch(notes, dev, IN_CREATE | IN_DELETE | IN_ATTRIB); watch(); pw_loop_add_io(l, notes, SPA_IO_IN, false, opened, NULL); soon(); }
    pw_main_loop_run(loop); return 0;
}
