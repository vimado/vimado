/* bin/bench-wlprobe.c — bench-xprobe's counterpart under somewm (#772).
 *
 * Injects key chords with a virtual keyboard (zwp_virtual_keyboard_v1) and
 * times them to two ends:
 *   pass   the end of the WM's last Lua refresh pass the key set off: the
 *          monotonic times bin/bench-wm-ops.lua appends to the -m file in
 *          "refresh" (the X probe's _BENCH_MARK; somewm has no X root)
 *   frame  the first frame the compositor presented after that pass, from
 *          ext-image-copy-capture-v1: a capture completes only on a frame
 *          with new damage, and its presentation_time event is the output's
 *          monotonic present time. somewm exposes no Lua frame signal, and
 *          wp_presentation only reports frames that carry a client's own
 *          surface, never the compositor-drawn bars
 * One long-lived process and a monotonic clock, like bench-xprobe.
 *
 * Usage: bench-wlprobe -m marks [-n N] [-g gap_ms] [-t timeout_ms] [-c chord_gap_ms]
 *                      [-H hold_ms] [-S settle_ms] SEQ...
 *   SEQ, -n -g -t -c -H -S: as bench-xprobe (keysym names, '+' in a chord,
 *   ',' between chords; -S keeps reading marks until settle_ms pass without one).
 * Output: "iter<TAB>seq<TAB>frame_us<TAB>first_us<TAB>pass_us" per iteration,
 *   all from the last chord's press: frame, the first mark, the last mark;
 *   "timeout" for a key without a mark, frame "noframe" for a pass that
 *   presented nothing new within 500 ms.
 * Keymap: xkbcommon's default names (XKB_DEFAULT_* or us), uploaded once.
 * Build: wayland-scanner client-header / private-code for
 *   bin/protocol/virtual-keyboard-unstable-v1.xml and the staging
 *   ext-image-capture-source-v1 / ext-image-copy-capture-v1, then
 *   cc -O2 -I. bench-wlprobe.c *-protocol.c -lwayland-client -lxkbcommon
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>

#include "ext-image-capture-source-v1-client-protocol.h"
#include "ext-image-copy-capture-v1-client-protocol.h"
#include "virtual-keyboard-unstable-v1-client-protocol.h"

#define MAXKEYS 8
#define RING 512
#define NOFRAME_MS 500

static long long now_us(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (long long)ts.tv_sec * 1000000 + ts.tv_nsec / 1000;
}

static void die(const char *msg) {
  fprintf(stderr, "bench-wlprobe: %s\n", msg);
  exit(1);
}

/* ── globals ────────────────────────────────────────────────────────────── */
static struct wl_display *dpy;
static struct wl_shm *shm;
static struct wl_seat *seat;
static struct wl_output *output;
static struct zwp_virtual_keyboard_manager_v1 *vkm;
static struct ext_output_image_capture_source_manager_v1 *srcm;
static struct ext_image_copy_capture_manager_v1 *capm;

static void reg_global(void *data, struct wl_registry *r, uint32_t name, const char *iface,
                       uint32_t version) {
  (void)data;
  (void)version;
  if (!strcmp(iface, wl_shm_interface.name))
    shm = wl_registry_bind(r, name, &wl_shm_interface, 1);
  else if (!strcmp(iface, wl_seat_interface.name) && !seat)
    seat = wl_registry_bind(r, name, &wl_seat_interface, 1);
  else if (!strcmp(iface, wl_output_interface.name) && !output)
    output = wl_registry_bind(r, name, &wl_output_interface, 1);
  else if (!strcmp(iface, zwp_virtual_keyboard_manager_v1_interface.name))
    vkm = wl_registry_bind(r, name, &zwp_virtual_keyboard_manager_v1_interface, 1);
  else if (!strcmp(iface, ext_output_image_capture_source_manager_v1_interface.name))
    srcm = wl_registry_bind(r, name, &ext_output_image_capture_source_manager_v1_interface, 1);
  else if (!strcmp(iface, ext_image_copy_capture_manager_v1_interface.name))
    capm = wl_registry_bind(r, name, &ext_image_copy_capture_manager_v1_interface, 1);
}
static void reg_remove(void *data, struct wl_registry *r, uint32_t name) {
  (void)data;
  (void)r;
  (void)name;
}
static const struct wl_registry_listener reg_listener = {reg_global, reg_remove};

/* ── frames: one capture in flight, re-armed on each ready ──────────────── */
static struct ext_image_copy_capture_session_v1 *session;
static struct wl_buffer *buffer;
static uint32_t buf_w, buf_h, buf_fmt = UINT32_MAX;
static int session_done;
static long long frames[RING]; /* presentation times, us */
static long long nframes;
static long long pending_pt;
static int in_flight, stale; /* a capture is out; the buffer must be remade first */

static void capture(void);

static void fr_transform(void *d, struct ext_image_copy_capture_frame_v1 *f, uint32_t t) {
  (void)d, (void)f, (void)t;
}
static void fr_damage(void *d, struct ext_image_copy_capture_frame_v1 *f, int32_t x, int32_t y,
                      int32_t w, int32_t h) {
  (void)d, (void)f, (void)x, (void)y, (void)w, (void)h;
}
static void fr_time(void *d, struct ext_image_copy_capture_frame_v1 *f, uint32_t hi, uint32_t lo,
                    uint32_t ns) {
  (void)d, (void)f;
  pending_pt = (long long)((((uint64_t)hi << 32) | lo) * 1000000ULL) + ns / 1000;
}
static void fr_ready(void *d, struct ext_image_copy_capture_frame_v1 *f) {
  (void)d;
  /* a frame without presentation_time: when it arrived */
  frames[nframes % RING] = pending_pt ? pending_pt : now_us();
  nframes++;
  pending_pt = 0;
  in_flight = 0;
  ext_image_copy_capture_frame_v1_destroy(f);
  capture();
}
static void fr_failed(void *d, struct ext_image_copy_capture_frame_v1 *f, uint32_t reason) {
  (void)d;
  in_flight = 0;
  ext_image_copy_capture_frame_v1_destroy(f);
  if (reason == EXT_IMAGE_COPY_CAPTURE_FRAME_V1_FAILURE_REASON_STOPPED) die("capture session stopped");
  capture();
}
static const struct ext_image_copy_capture_frame_v1_listener fr_listener = {
    fr_transform, fr_damage, fr_time, fr_ready, fr_failed};

static void make_buffer(void);
/* one frame at a time (duplicate_frame); a new size (done) waits for it */
static void capture(void) {
  if (in_flight || !session_done) return;
  if (stale) make_buffer();
  in_flight = 1;
  struct ext_image_copy_capture_frame_v1 *f = ext_image_copy_capture_session_v1_create_frame(session);
  ext_image_copy_capture_frame_v1_add_listener(f, &fr_listener, NULL);
  ext_image_copy_capture_frame_v1_attach_buffer(f, buffer);
  ext_image_copy_capture_frame_v1_damage_buffer(f, 0, 0, (int32_t)buf_w, (int32_t)buf_h);
  ext_image_copy_capture_frame_v1_capture(f);
}

static void make_buffer(void) {
  int stride = (int)buf_w * 4, size = stride * (int)buf_h;
  int fd = memfd_create("bench-wlprobe", MFD_CLOEXEC);
  if (fd < 0 || ftruncate(fd, size) < 0) die("memfd");
  struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, size);
  if (buffer) wl_buffer_destroy(buffer);
  buffer = wl_shm_pool_create_buffer(pool, 0, (int32_t)buf_w, (int32_t)buf_h, stride, buf_fmt);
  wl_shm_pool_destroy(pool);
  close(fd);
  stale = 0;
}

static void se_size(void *d, struct ext_image_copy_capture_session_v1 *s, uint32_t w, uint32_t h) {
  (void)d, (void)s;
  buf_w = w, buf_h = h;
}
static void se_shm(void *d, struct ext_image_copy_capture_session_v1 *s, uint32_t fmt) {
  (void)d, (void)s;
  /* 32-bit formats only: the buffer is w * 4 wide */
  if (buf_fmt == UINT32_MAX && (fmt == WL_SHM_FORMAT_XRGB8888 || fmt == WL_SHM_FORMAT_ARGB8888 ||
                                 fmt == WL_SHM_FORMAT_XBGR8888 || fmt == WL_SHM_FORMAT_ABGR8888))
    buf_fmt = fmt;
}
static void se_dev(void *d, struct ext_image_copy_capture_session_v1 *s, struct wl_array *a) {
  (void)d, (void)s, (void)a;
}
static void se_dmafmt(void *d, struct ext_image_copy_capture_session_v1 *s, uint32_t f,
                      struct wl_array *m) {
  (void)d, (void)s, (void)f, (void)m;
}
static void se_done(void *d, struct ext_image_copy_capture_session_v1 *s) {
  (void)d, (void)s;
  if (buf_fmt == UINT32_MAX) die("no 32-bit shm format to capture into");
  session_done = stale = 1;
  capture();
}
static void se_stopped(void *d, struct ext_image_copy_capture_session_v1 *s) {
  (void)d, (void)s;
  die("capture session stopped");
}
static const struct ext_image_copy_capture_session_v1_listener se_listener = {
    se_size, se_shm, se_dev, se_dmafmt, se_done, se_stopped};

/* ── marks: lines of monotonic us appended by bench-wm-ops.lua ──────────── */
static int marks_fd = -1;
static char mbuf[4096];
static size_t mlen;
static long long marks[RING];
static long long nmarks;

static void read_marks(void) {
  for (;;) {
    ssize_t r = read(marks_fd, mbuf + mlen, sizeof mbuf - 1 - mlen);
    if (r <= 0) break;
    mlen += (size_t)r;
    mbuf[mlen] = 0;
    char *line = mbuf, *nl;
    while ((nl = strchr(line, '\n'))) {
      *nl = 0;
      marks[nmarks % RING] = atoll(line);
      nmarks++;
      line = nl + 1;
    }
    mlen = strlen(line);
    memmove(mbuf, line, mlen);
  }
}

/* dispatch Wayland events and read marks until `until` (us) */
static void pump(long long until) {
  struct pollfd pfd = {.fd = wl_display_get_fd(dpy), .events = POLLIN};
  for (;;) {
    while (wl_display_prepare_read(dpy) != 0) wl_display_dispatch_pending(dpy);
    wl_display_flush(dpy);
    /* marks come from a plain file: look again every millisecond */
    int ms = until > now_us() ? 1 : 0;
    if (poll(&pfd, 1, ms) > 0)
      wl_display_read_events(dpy);
    else
      wl_display_cancel_read(dpy);
    wl_display_dispatch_pending(dpy);
    read_marks();
    if (now_us() >= until) return;
  }
}

/* the first mark at or after t, or 0; *idx where it is */
static long long mark_after(long long t, long long from, long long *idx) {
  if (from < nmarks - RING) from = nmarks - RING;
  for (long long i = from; i < nmarks; i++)
    if (marks[i % RING] >= t) {
      if (idx) *idx = i;
      return marks[i % RING];
    }
  return 0;
}
static long long frame_after(long long t) {
  long long lo = nframes > RING ? nframes - RING : 0;
  for (long long i = lo; i < nframes; i++)
    if (frames[i % RING] >= t) return frames[i % RING];
  return 0;
}

/* ── keys ───────────────────────────────────────────────────────────────── */
static struct zwp_virtual_keyboard_v1 *vk;
static struct xkb_keymap *keymap;
static struct xkb_state *xstate;
static int hold_ms = 40, settle_ms = 0;

static const char *alias(const char *k) {
  if (!strcmp(k, "super")) return "Super_L";
  if (!strcmp(k, "shift")) return "Shift_L";
  if (!strcmp(k, "ctrl")) return "Control_L";
  if (!strcmp(k, "alt")) return "Alt_L";
  return k;
}

static xkb_keycode_t code(const char *name) {
  xkb_keysym_t ks = xkb_keysym_from_name(alias(name), XKB_KEYSYM_NO_FLAGS);
  if (ks == XKB_KEY_NoSymbol) ks = xkb_keysym_from_name(alias(name), XKB_KEYSYM_CASE_INSENSITIVE);
  xkb_keycode_t lo = xkb_keymap_min_keycode(keymap), hi = xkb_keymap_max_keycode(keymap);
  for (xkb_keycode_t kc = lo; ks != XKB_KEY_NoSymbol && kc <= hi; kc++) {
    const xkb_keysym_t *syms;
    int n = xkb_keymap_key_get_syms_by_level(keymap, kc, 0, 0, &syms);
    for (int i = 0; i < n; i++)
      if (syms[i] == ks) return kc;
  }
  fprintf(stderr, "bench-wlprobe: no keycode for '%s'\n", name);
  exit(2);
}

static void send_key(xkb_keycode_t kc, int down) {
  uint32_t t = (uint32_t)(now_us() / 1000);
  zwp_virtual_keyboard_v1_key(vk, t, kc - 8, down ? WL_KEYBOARD_KEY_STATE_PRESSED : WL_KEYBOARD_KEY_STATE_RELEASED);
  xkb_state_update_key(xstate, kc, down ? XKB_KEY_DOWN : XKB_KEY_UP);
  zwp_virtual_keyboard_v1_modifiers(vk, xkb_state_serialize_mods(xstate, XKB_STATE_MODS_DEPRESSED),
                                    xkb_state_serialize_mods(xstate, XKB_STATE_MODS_LATCHED),
                                    xkb_state_serialize_mods(xstate, XKB_STATE_MODS_LOCKED),
                                    xkb_state_serialize_layout(xstate, XKB_STATE_LAYOUT_EFFECTIVE));
  wl_display_flush(dpy);
}

static void keys(const xkb_keycode_t *kc, int n, int down) {
  if (down)
    for (int i = 0; i < n; i++) send_key(kc[i], 1);
  else
    for (int i = n - 1; i >= 0; i--) send_key(kc[i], 0);
}

static int parse(char *spec, xkb_keycode_t *kc) {
  int n = 0;
  char *save = NULL;
  for (char *k = strtok_r(spec, "+", &save); k && n < MAXKEYS; k = strtok_r(NULL, "+", &save))
    kc[n++] = code(k);
  return n;
}

static void upload_keymap(void) {
  struct xkb_context *ctx = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
  if (!ctx) die("xkb context");
  keymap = xkb_keymap_new_from_names(ctx, NULL, XKB_KEYMAP_COMPILE_NO_FLAGS);
  if (!keymap) die("cannot compile the default xkb keymap");
  xstate = xkb_state_new(keymap);
  char *s = xkb_keymap_get_as_string(keymap, XKB_KEYMAP_FORMAT_TEXT_V1);
  size_t size = strlen(s) + 1;
  int fd = memfd_create("bench-wlprobe-keymap", MFD_CLOEXEC);
  if (fd < 0 || write(fd, s, size) != (ssize_t)size) die("keymap memfd");
  zwp_virtual_keyboard_v1_keymap(vk, WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1, fd, (uint32_t)size);
  close(fd);
  free(s);
}

/* the wait for marks after t0: the first one up to `until`, then (-S) the
 * last before a settle_ms quiet; -> first mark or 0 */
static long long wait_first(long long t0, long long until, long long *idx) {
  for (;;) {
    long long m = mark_after(t0, 0, idx);
    if (m) return m;
    if (now_us() >= until) return 0;
    pump(now_us() + 1000 < until ? now_us() + 1000 : until);
  }
}

/* -> frame us; first and pass via pointers; -1 on no mark */
static long long send_seq(const char *seq, int chord_gap, int timeout_ms, long long *first,
                          long long *pass) {
  char buf[256], *save = NULL;
  char *chords[MAXKEYS];
  int nc = 0;
  snprintf(buf, sizeof buf, "%s", seq);
  for (char *c = strtok_r(buf, ",", &save); c && nc < MAXKEYS; c = strtok_r(NULL, ",", &save))
    chords[nc++] = c;
  for (int c = 0; c < nc; c++) {
    xkb_keycode_t kc[MAXKEYS];
    int n = parse(chords[c], kc);
    if (c < nc - 1) {
      keys(kc, n, 1);
      pump(now_us() + hold_ms * 1000LL);
      keys(kc, n, 0);
      pump(now_us() + chord_gap * 1000LL);
      continue;
    }
    long long t0 = now_us(), idx = 0;
    keys(kc, n, 1);
    long long got = wait_first(t0, t0 + hold_ms * 1000LL, &idx);
    if (!got) {
      if (now_us() < t0 + hold_ms * 1000LL) pump(t0 + hold_ms * 1000LL);
      keys(kc, n, 0);
      got = wait_first(t0, t0 + timeout_ms * 1000LL, &idx);
    } else {
      pump(t0 + hold_ms * 1000LL);
      keys(kc, n, 0);
    }
    if (!got) return -1;
    *first = got - t0;
    long long last = got, until = t0 + timeout_ms * 1000LL;
    if (settle_ms > 0) {
      for (;;) {
        long long quiet = last + settle_ms * 1000LL;
        if (quiet > until) quiet = until;
        long long next = mark_after(last + 1, idx + 1, &idx);
        if (next) {
          last = next;
          continue;
        }
        if (now_us() >= quiet) break;
        pump(now_us() + 1000);
      }
    }
    *pass = last - t0;
    long long fr, fdead = last + NOFRAME_MS * 1000LL;
    while (!(fr = frame_after(last)) && now_us() < fdead) pump(now_us() + 1000);
    return fr ? fr - t0 : 0;
  }
  return -1;
}

int main(int argc, char **argv) {
  int n = 100, gap = 80, timeout = 3000, chord_gap = 30, opt;
  const char *marks_path = NULL;
  while ((opt = getopt(argc, argv, "m:n:g:t:c:H:S:")) != -1) {
    switch (opt) {
      case 'm': marks_path = optarg; break;
      case 'n': n = atoi(optarg); break;
      case 'g': gap = atoi(optarg); break;
      case 't': timeout = atoi(optarg); break;
      case 'c': chord_gap = atoi(optarg); break;
      case 'H': hold_ms = atoi(optarg); break;
      case 'S': settle_ms = atoi(optarg); break;
      default:
        fprintf(stderr, "usage: %s -m marks [-n N] [-g gap_ms] [-t timeout_ms] [-c chord_gap_ms] [-H hold_ms] [-S settle_ms] SEQ...\n", argv[0]);
        return 2;
    }
  }
  int nseq = argc - optind;
  if (nseq < 1 || !marks_path) {
    fprintf(stderr, "bench-wlprobe: need -m marks and a key sequence\n");
    return 2;
  }
  marks_fd = open(marks_path, O_RDONLY | O_CREAT | O_CLOEXEC, 0600);
  if (marks_fd < 0) die("cannot open the marks file");
  lseek(marks_fd, 0, SEEK_END);
  if (!(dpy = wl_display_connect(NULL))) die("cannot connect to the Wayland display");
  struct wl_registry *reg = wl_display_get_registry(dpy);
  wl_registry_add_listener(reg, &reg_listener, NULL);
  wl_display_roundtrip(dpy);
  if (!shm || !seat || !output) die("no wl_shm, wl_seat or wl_output");
  if (!vkm) die("no zwp_virtual_keyboard_manager_v1");
  if (!srcm || !capm) die("no ext-image-copy-capture-v1 (or its output source)");
  vk = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(vkm, seat);
  upload_keymap();
  struct ext_image_capture_source_v1 *src =
      ext_output_image_capture_source_manager_v1_create_source(srcm, output);
  session = ext_image_copy_capture_manager_v1_create_session(capm, src, 0);
  ext_image_copy_capture_session_v1_add_listener(session, &se_listener, NULL);
  wl_display_roundtrip(dpy);
  /* the first capture completes at once: let it, so frames are the key's */
  pump(now_us() + 200 * 1000LL);
  if (!session_done) die("capture session never sent done");
  /* a capture must wait for damage, never make frames itself: idle ones say so */
  long long idle0 = nframes;
  pump(now_us() + 500 * 1000LL);
  fprintf(stderr, "bench-wlprobe: %lld frames in 500 ms idle\n", nframes - idle0);
  int misses = 0;
  for (int i = 0; i < n; i++) {
    int s = i % nseq;
    read_marks(); /* a restore's or a late pass's marks aren't ours */
    long long first = 0, pass = 0;
    long long us = send_seq(argv[optind + s], chord_gap, timeout, &first, &pass);
    if (us > 0)
      printf("%d\t%d\t%lld\t%lld\t%lld\n", i + 1, s, us, first, pass);
    else if (us == 0)
      printf("%d\t%d\tnoframe\t%lld\t%lld\n", i + 1, s, first, pass);
    else {
      printf("%d\t%d\ttimeout\n", i + 1, s);
      misses++;
    }
    fflush(stdout);
    pump(now_us() + gap * 1000LL);
  }
  zwp_virtual_keyboard_v1_destroy(vk);
  wl_display_roundtrip(dpy);
  wl_display_disconnect(dpy);
  return misses == n ? 1 : 0;
}
