/* margay-box SOCKET ARGUMENTS...: runs bwrap ARGUMENTS... with two more walls that bwrap can't build itself (margay-open-safely uses it).
   SOCKET is made here: a door to the screen where the desktop knows that somebody untrusted comes in. A program can show its window
   through it, but not take screenshots, watch the clipboard, press keys or list your windows.
   And a filter closes the parts of Linux that a viewer never needs, so there is less to attack. */
#define _GNU_SOURCE
#include "security-context-v1.h"
#include <errno.h>
#include <fcntl.h>
#include <sched.h>
#include <seccomp.h>
#include <stdio.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

static struct wp_security_context_manager_v1 *manager;
static void global(void *data, struct wl_registry *r, uint32_t name, const char *what, uint32_t version) {
    (void)data; (void)version;
    if (!strcmp(what, wp_security_context_manager_v1_interface.name)) manager = wl_registry_bind(r, name, &wp_security_context_manager_v1_interface, 1);
}
static void gone(void *data, struct wl_registry *r, uint32_t name) { (void)data; (void)r; (void)name; }

static int door(const char *path) {
    static const struct wl_registry_listener listener = {global, gone};
    struct sockaddr_un a = {.sun_family = AF_UNIX}; int ends[2], s = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0); struct wl_display *d = wl_display_connect(NULL);
    if (!d || s < 0 || strlen(path) >= sizeof a.sun_path) return -1;
    wl_registry_add_listener(wl_display_get_registry(d), &listener, NULL);
    if (wl_display_roundtrip(d) < 0 || !manager) return -1;
    strcpy(a.sun_path, path); if (bind(s, (struct sockaddr *)&a, sizeof a) || listen(s, 8) || pipe(ends)) return -1;
    struct wp_security_context_v1 *c = wp_security_context_manager_v1_create_listener(manager, s, ends[0]); /* the door closes when everything in the box has ended: it all holds ends[1] */
    wp_security_context_v1_set_sandbox_engine(c, "org.margaylinux.box"); wp_security_context_v1_set_app_id(c, "margay-open-safely"); wp_security_context_v1_set_instance_id(c, path);
    wp_security_context_v1_commit(c); int r = wl_display_roundtrip(d); wl_display_disconnect(d); close(ends[0]); return r < 0 ? -1 : 0;
}

static int filter(void) {
    static const char *no[] = {"syslog", "acct", "quotactl", "add_key", "keyctl", "request_key", "move_pages", "migrate_pages", "unshare", "setns", "mount", "umount2", "pivot_root", "chroot", "ptrace", "process_vm_readv", "process_vm_writev",
        "kcmp", "perf_event_open", "bpf", "userfaultfd", "kexec_load", "kexec_file_load", "init_module", "finit_module", "delete_module", "open_by_handle_at", "swapon", "swapoff", "reboot", "settimeofday", "clock_settime", "clock_adjtime",
        "adjtimex", "iopl", "ioperm", "modify_ldt", "personality", "fanotify_init", "pidfd_getfd", "vhangup", NULL},
        *unknown[] = {"clone3", "io_uring_setup", "io_uring_enter", "io_uring_register", "open_tree", "move_mount", "fsopen", "fsconfig", "fsmount", "fspick", "mount_setattr", "quotactl_fd", NULL}; /* programs then use the older way */
    scmp_filter_ctx f = seccomp_init(SCMP_ACT_ALLOW); int bad = !f, out = memfd_create("filter", 0);
    for (const char **n = no; *n; n++) bad |= seccomp_rule_add(f, SCMP_ACT_ERRNO(EPERM), seccomp_syscall_resolve_name(*n), 0) != 0;
    for (const char **n = unknown; *n; n++) bad |= seccomp_rule_add(f, SCMP_ACT_ERRNO(ENOSYS), seccomp_syscall_resolve_name(*n), 0) != 0;
    bad |= seccomp_rule_add(f, SCMP_ACT_ERRNO(EPERM), SCMP_SYS(clone), 1, SCMP_A0(SCMP_CMP_MASKED_EQ, CLONE_NEWUSER, CLONE_NEWUSER)) != 0;
    bad |= seccomp_rule_add(f, SCMP_ACT_ERRNO(EPERM), SCMP_SYS(ioctl), 1, SCMP_A1(SCMP_CMP_MASKED_EQ, 0xffffffffu, TIOCSTI)) != 0; /* typing into the terminal it was started from */
    bad |= seccomp_rule_add(f, SCMP_ACT_ERRNO(EPERM), SCMP_SYS(ioctl), 1, SCMP_A1(SCMP_CMP_MASKED_EQ, 0xffffffffu, TIOCLINUX)) != 0;
    bad |= seccomp_rule_add(f, SCMP_ACT_ERRNO(EAFNOSUPPORT), SCMP_SYS(socket), 1, SCMP_A0(SCMP_CMP_NE, AF_UNIX)) != 0;
    if (bad || out < 0 || seccomp_export_bpf(f, out) || lseek(out, 0, SEEK_SET)) return -1;
    return out;
}

int main(int c, char **v) {
    char n[16], *a[c + 3]; int f;
    if (c < 3) { fputs("margay-box SOCKET ARGUMENTS...: see margay-open-safely\n", stderr); return 2; }
    if ((*v[1] && door(v[1])) || (f = filter()) < 0) { fputs("margay-box: the box can't be closed properly here, so it stays shut\n", stderr); return 70; } /* an empty SOCKET: no window */
    snprintf(n, sizeof n, "%d", f); a[0] = "bwrap"; a[1] = "--seccomp"; a[2] = n; memcpy(a + 3, v + 2, (c - 1) * sizeof *v); /* with the NULL at the end */
    execvp("bwrap", a); perror("bwrap"); return 70;
}
