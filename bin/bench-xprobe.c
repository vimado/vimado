/* bin/bench-xprobe.c — key-to-effect latency probe for bin/bench-wm-ops.sh.
 *
 * Injects key chords with XTEST and waits for the WM's end-of-pass marker:
 * a PropertyNotify of _BENCH_MARK on the root window, which bin/bench-wm-ops.lua
 * sets in awesome's "refresh" once the op's signal fired. One long-lived
 * process and a monotonic clock, so no xdotool fork/exec lands in the numbers.
 *
 * Usage: bench-xprobe [-n N] [-g gap_ms] [-t timeout_ms] [-c chord_gap_ms] [-H hold_ms]
 *                     [-S settle_ms] SEQ...
 *   SEQ: chords separated by ',', keys in a chord by '+', modifiers first
 *        ("super+shift+2", "super+w,x"). Iterations cycle through the SEQs.
 *   A multi-chord SEQ sends its chords -c ms apart (default 30, a fast typist)
 *   and times from the last one: the key the user waits on. -H: ms each
 *   chord is held before its release (default 40); the marker counts during
 *   the hold as well as after it.
 * Output: one "iter<TAB>seq<TAB>usec" line per iteration ("timeout" on a miss).
 * -S settle_ms: after the first marker, keep reading markers until settle_ms
 *   pass without one (bounded by -t); usec is then the last marker, the end of
 *   the work the key set off (deferred repaints, async replies), and a 4th
 *   column holds the first.
 * Build: cc -O2 -o bench-xprobe bench-xprobe.c -lX11 -lXtst
 */
#include <X11/Xlib.h>
#include <X11/extensions/XTest.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

#define MAXKEYS 8

static long long now_us(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (long long)ts.tv_sec * 1000000 + ts.tv_nsec / 1000;
}

static const char *alias(const char *k) {
  if (!strcmp(k, "super")) return "Super_L";
  if (!strcmp(k, "shift")) return "Shift_L";
  if (!strcmp(k, "ctrl")) return "Control_L";
  if (!strcmp(k, "alt")) return "Alt_L";
  return k;
}

static KeyCode code(Display *d, const char *name) {
  KeySym ks = XStringToKeysym(alias(name));
  KeyCode kc = ks == NoSymbol ? 0 : XKeysymToKeycode(d, ks);
  if (!kc) {
    fprintf(stderr, "bench-xprobe: no keycode for '%s'\n", name);
    exit(2);
  }
  return kc;
}

static int hold_ms = 40;
static int settle_ms = 0;
static Atom mark;

/* the time the marker changes, or 0 if `until` (us) passes first */
static long long wait_mark(Display *d, long long until) {
  struct pollfd pfd = {.fd = ConnectionNumber(d), .events = POLLIN};
  for (;;) {
    while (XPending(d)) {
      XEvent ev;
      XNextEvent(d, &ev);
      if (ev.type == PropertyNotify && ev.xproperty.atom == mark) return now_us();
    }
    int left = (int)((until - now_us()) / 1000);
    if (left <= 0 || poll(&pfd, 1, left) <= 0) return 0;
  }
}

static int parse(Display *d, char *spec, KeyCode *kc) {
  int n = 0;
  char *save = NULL;
  for (char *k = strtok_r(spec, "+", &save); k && n < MAXKEYS; k = strtok_r(NULL, "+", &save))
    kc[n++] = code(d, k);
  return n;
}

static void keys(Display *d, const KeyCode *kc, int n, Bool down) {
  if (down)
    for (int i = 0; i < n; i++) XTestFakeKeyEvent(d, kc[i], True, CurrentTime);
  else
    for (int i = n - 1; i >= 0; i--) XTestFakeKeyEvent(d, kc[i], False, CurrentTime);
  XFlush(d);
}

/* Send the chords; time the last one from its press to the marker, which is
 * watched during the hold too (a WM may finish before the release, or only on
 * it). Each chord is held hold_ms like a person's: a zero-length tap can
 * release Mod before a grab the press starts is up. -> usec, or -1 */
static long long send_seq(Display *d, const char *seq, int chord_gap, int timeout_ms,
                          long long *first) {
  char buf[256], *save = NULL;
  char *chords[MAXKEYS];
  int nc = 0;
  snprintf(buf, sizeof buf, "%s", seq);
  for (char *c = strtok_r(buf, ",", &save); c && nc < MAXKEYS; c = strtok_r(NULL, ",", &save))
    chords[nc++] = c;
  for (int c = 0; c < nc; c++) {
    KeyCode kc[MAXKEYS];
    int n = parse(d, chords[c], kc);
    if (c < nc - 1) {
      keys(d, kc, n, True);
      usleep((useconds_t)hold_ms * 1000);
      keys(d, kc, n, False);
      usleep((useconds_t)chord_gap * 1000);
      continue;
    }
    long long t0 = now_us();
    keys(d, kc, n, True);
    long long got = wait_mark(d, t0 + hold_ms * 1000LL);
    if (!got) {
      keys(d, kc, n, False);
      got = wait_mark(d, t0 + timeout_ms * 1000LL);
    } else {
      long long rest = t0 + hold_ms * 1000LL - now_us();
      if (rest > 0) usleep((useconds_t)rest);
      keys(d, kc, n, False);
    }
    if (!got) return -1;
    *first = got - t0;
    /* settle: the last marker before a quiet settle_ms; the hold's release
     * above already happened, so its own pass counts too */
    if (settle_ms > 0) {
      long long until = t0 + timeout_ms * 1000LL, next;
      for (;;) {
        long long quiet = got + settle_ms * 1000LL;
        if (quiet > until) quiet = until;
        if (!(next = wait_mark(d, quiet))) break;
        got = next;
      }
    }
    return got - t0;
  }
  return -1;
}

static void drain(Display *d) {
  XSync(d, False);
  while (XPending(d)) {
    XEvent ev;
    XNextEvent(d, &ev);
  }
}

int main(int argc, char **argv) {
  int n = 100, gap = 80, timeout = 3000, chord_gap = 30, opt;
  while ((opt = getopt(argc, argv, "n:g:t:c:H:S:")) != -1) {
    switch (opt) {
      case 'n': n = atoi(optarg); break;
      case 'g': gap = atoi(optarg); break;
      case 't': timeout = atoi(optarg); break;
      case 'c': chord_gap = atoi(optarg); break;
      case 'H': hold_ms = atoi(optarg); break;
      case 'S': settle_ms = atoi(optarg); break;
      default: fprintf(stderr, "usage: %s [-n N] [-g gap_ms] [-t timeout_ms] [-c chord_gap_ms] [-H hold_ms] [-S settle_ms] SEQ...\n", argv[0]); return 2;
    }
  }
  int nseq = argc - optind;
  if (nseq < 1) {
    fprintf(stderr, "bench-xprobe: no key sequence\n");
    return 2;
  }
  Display *d = XOpenDisplay(NULL);
  if (!d) {
    fprintf(stderr, "bench-xprobe: cannot open display\n");
    return 1;
  }
  int ev, er, maj, min;
  if (!XTestQueryExtension(d, &ev, &er, &maj, &min)) {
    fprintf(stderr, "bench-xprobe: no XTEST on this display\n");
    return 1;
  }
  mark = XInternAtom(d, "_BENCH_MARK", False);
  XSelectInput(d, DefaultRootWindow(d), PropertyChangeMask);
  int misses = 0;
  for (int i = 0; i < n; i++) {
    int s = i % nseq;
    drain(d); /* a restore's or a late pass's marker isn't ours */
    long long first = 0;
    long long us = send_seq(d, argv[optind + s], chord_gap, timeout, &first);
    if (us >= 0 && settle_ms > 0)
      printf("%d\t%d\t%lld\t%lld\n", i + 1, s, us, first);
    else if (us >= 0)
      printf("%d\t%d\t%lld\n", i + 1, s, us);
    else {
      printf("%d\t%d\ttimeout\n", i + 1, s);
      misses++;
    }
    fflush(stdout);
    usleep((useconds_t)gap * 1000);
  }
  XCloseDisplay(d);
  return misses == n ? 1 : 0;
}
