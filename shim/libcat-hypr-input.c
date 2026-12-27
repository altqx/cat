#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <glib.h>
#include <glib-unix.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

typedef void (*run_js_fn)(void *web_view, const char *script, void *cancellable,
                          void *callback, void *user_data);

static run_js_fn real_run_js = NULL;
static void *overlay_wv = NULL;
static char *last_prefix = NULL;
static char *last_suffix = NULL;
static int ev_fd = -1;
static int ev_watch_installed = 0;

static void init_real(void) {
    if (!real_run_js) {
        real_run_js = (run_js_fn)dlsym(RTLD_NEXT, "webkit_web_view_run_javascript");
    }
}

static int ensure_socket(void) {
    if (ev_fd >= 0) return ev_fd;
    const char *path = getenv("CAT_CURSOR_EV_SOCK");
    if (!path || !*path) return -1;

    int fd = socket(AF_UNIX, SOCK_DGRAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
    if (fd < 0) return -1;

    struct sockaddr_un addr;
    memset(&addr, 0, sizeof(addr));
    addr.sun_family = AF_UNIX;
    if (strlen(path) >= sizeof(addr.sun_path)) {
        close(fd);
        return -1;
    }
    strncpy(addr.sun_path, path, sizeof(addr.sun_path) - 1);
    unlink(path);
    if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
        close(fd);
        return -1;
    }
    ev_fd = fd;
    return ev_fd;
}

static int drain_events(char *out, size_t cap) {
    int fd = ensure_socket();
    if (fd < 0) return 0;

    size_t used = 0;
    int count = 0;
    char pkt[256];
    for (int i = 0; i < 32; i++) {
        ssize_t n = recv(fd, pkt, sizeof(pkt) - 1, MSG_DONTWAIT);
        if (n <= 0) break;
        pkt[n] = '\0';
        /* Expect valid JSON array fragment like ["wheel",0,-100] or ["vol",1] */
        if (pkt[0] != '[') continue;
        size_t need = (size_t)n + (count > 0 ? 1 : 0);
        if (used + need + 1 >= cap) break;
        if (count > 0) out[used++] = ',';
        memcpy(out + used, pkt, (size_t)n);
        used += (size_t)n;
        count++;
    }
    out[used] = '\0';
    return count;
}

static gboolean on_ev_readable(gint fd, GIOCondition cond, gpointer user_data) {
    (void)fd;
    (void)cond;
    (void)user_data;
    if (!real_run_js || !overlay_wv || !last_prefix || !last_suffix) {
        char discard[256];
        while (recv(ev_fd, discard, sizeof(discard), MSG_DONTWAIT) > 0) {}
        return G_SOURCE_CONTINUE;
    }
    char extra[2048];
    if (drain_events(extra, sizeof(extra)) <= 0) {
        return G_SOURCE_CONTINUE;
    }
    size_t plen = strlen(last_prefix);
    size_t elen = strlen(extra);
    size_t slen = strlen(last_suffix);
    char *buf = (char *)malloc(plen + elen + slen + 1);
    if (!buf) return G_SOURCE_CONTINUE;
    memcpy(buf, last_prefix, plen);
    memcpy(buf + plen, extra, elen);
    memcpy(buf + plen + elen, last_suffix, slen + 1);
    real_run_js(overlay_wv, buf, NULL, NULL, NULL);
    free(buf);
    return G_SOURCE_CONTINUE;
}

void webkit_web_view_run_javascript(void *web_view, const char *script,
                                    void *cancellable, void *callback,
                                    void *user_data) {
    init_real();
    if (!real_run_js) return;

    if (script) {
        const char *ev_key = strstr(script, "\"ev\":[");
        if (ev_key) {
            const char *ev_start = ev_key + 6; /* right after "ev":[ */
            const char *ev_end = ev_start;
            int depth = 1;
            while (*ev_end && depth > 0) {
                if (*ev_end == '[') depth++;
                else if (*ev_end == ']') depth--;
                if (depth > 0) ev_end++;
            }
            if (*ev_end == ']') {
                overlay_wv = web_view;
                free(last_prefix);
                free(last_suffix);
                last_prefix = strndup(script, (size_t)(ev_start - script));
                last_suffix = strdup(ev_end);

                if (!ev_watch_installed) {
                    int fd = ensure_socket();
                    if (fd >= 0) {
                        g_unix_fd_add(fd, G_IO_IN, on_ev_readable, NULL);
                        ev_watch_installed = 1;
                    }
                }

                char extra[2048];
                if (drain_events(extra, sizeof(extra)) > 0) {
                    int has_existing = (ev_end > ev_start);
                    size_t plen = (size_t)(ev_start - script);
                    size_t elen = strlen(extra);
                    size_t rlen = strlen(ev_start);
                    char *buf = (char *)malloc(plen + elen + (has_existing ? 1 : 0) + rlen + 1);
                    if (buf) {
                        memcpy(buf, script, plen);
                        memcpy(buf + plen, extra, elen);
                        size_t pos = plen + elen;
                        if (has_existing) buf[pos++] = ',';
                        memcpy(buf + pos, ev_start, rlen + 1);
                        real_run_js(web_view, buf, cancellable, callback, user_data);
                        free(buf);
                        return;
                    }
                }
            }
        }
    }

    real_run_js(web_view, script, cancellable, callback, user_data);
}
