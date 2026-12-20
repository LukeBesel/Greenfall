// Copied unchanged from tools/opus/o218/denyfs.c (opus/O218-6762a034) for O219.
// O218 denial injector (LD_PRELOAD), derived from O019's crashfs.c (opus/O019-6762a034).
// Unlike O019 (every mutation from op N on fails until the process ends), this denies
// chosen operations a chosen number of times while the process keeps running, so a
// GUT test can drive production code, deny one rename, and carry on.
//
// $DENYFS_ROOT  only paths starting with it are watched (the isolated XDG_DATA_HOME).
// $DENYFS_RULES a text file the test rewrites at will. Line 1: "gen <n>" (a new n resets
//               the use counters). Other lines: "<op> <suffix> <count> [errno]" where
//               op = rename_src | rename_dst | unlink | write_close
//               suffix = the watched path must end with it (e.g. "/profile.save")
//               count = how many matching calls to deny (-1 = all)
//               errno = EACCES (default) | EBUSY | EROFS | ENOSPC
//               write_close: the closed file is cut to half and fclose reports the error.
// $DENYFS_LOG   optional: one line per watched op ("op path [DENIED]").
// Build: gcc -shared -fPIC -O1 -o denyfs.so denyfs.c -ldl
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <fcntl.h>
#include <errno.h>
#include <sys/types.h>

#define MAXR 32
#define MAXF 64
static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
static long gen_seen = -1;
static int used[MAXR];
static FILE *wf[MAXF];
static char wpath[MAXF][1024];

static const char *root(void) { const char *r = getenv("DENYFS_ROOT"); return r ? r : ""; }
static int watched(const char *p) { const char *r = root(); return p && *r && strncmp(p, r, strlen(r)) == 0; }
static int ends(const char *p, const char *s) { size_t a = strlen(p), b = strlen(s); return a >= b && strcmp(p + a - b, s) == 0; }

static void logop(const char *op, const char *p, int denied) {
	const char *lp = getenv("DENYFS_LOG");
	if (!lp) return;
	int fd = open(lp, O_WRONLY | O_CREAT | O_APPEND, 0644);
	if (fd < 0) return;
	char buf[1200];
	int n = snprintf(buf, sizeof buf, "%s\t%s%s\n", op, p, denied ? "\tDENIED" : "");
	if (n > 0) { ssize_t w = write(fd, buf, (size_t)n); (void)w; }
	close(fd);
}

// Returns the errno to fail with, or 0. Reads the rules file with raw syscalls.
static int decide(const char *op, const char *p) {
	const char *rp = getenv("DENYFS_RULES");
	if (!rp) return 0;
	int fd = open(rp, O_RDONLY);
	if (fd < 0) return 0;
	char buf[4096];
	ssize_t n = read(fd, buf, sizeof buf - 1);
	close(fd);
	if (n <= 0) return 0;
	buf[n] = 0;
	int err = 0;
	pthread_mutex_lock(&mu);
	char *save = NULL;
	char *line = strtok_r(buf, "\n", &save);
	long gen = 0;
	if (line && sscanf(line, "gen %ld", &gen) == 1) line = strtok_r(NULL, "\n", &save);
	if (gen != gen_seen) { gen_seen = gen; memset(used, 0, sizeof used); }
	for (int i = 0; line && i < MAXR; i++, line = strtok_r(NULL, "\n", &save)) {
		char o[32], suf[512], e[32] = "EACCES";
		int count = 0;
		int k = sscanf(line, "%31s %511s %d %31s", o, suf, &count, e);
		if (k < 3 || strcmp(o, op) != 0 || !ends(p, suf)) continue;
		if (count >= 0 && used[i] >= count) continue;
		used[i]++;
		err = strcmp(e, "EBUSY") == 0 ? EBUSY : strcmp(e, "EROFS") == 0 ? EROFS : strcmp(e, "ENOSPC") == 0 ? ENOSPC : EACCES;
		break;
	}
	pthread_mutex_unlock(&mu);
	return err;
}

FILE *fopen(const char *path, const char *mode) {
	static FILE *(*real)(const char *, const char *) = NULL;
	if (!real) real = dlsym(RTLD_NEXT, "fopen");
	FILE *f = real(path, mode);
	if (f && watched(path) && (strchr(mode, 'w') || strchr(mode, 'a') || strchr(mode, '+'))) {
		pthread_mutex_lock(&mu);
		for (int i = 0; i < MAXF; i++) if (!wf[i]) { wf[i] = f; strncpy(wpath[i], path, 1023); break; }
		pthread_mutex_unlock(&mu);
	}
	return f;
}
FILE *fopen64(const char *path, const char *mode) { return fopen(path, mode); }

int fclose(FILE *f) {
	static int (*real)(FILE *) = NULL;
	if (!real) real = dlsym(RTLD_NEXT, "fclose");
	char p[1024] = {0};
	pthread_mutex_lock(&mu);
	for (int i = 0; i < MAXF; i++) if (wf[i] == f) { strncpy(p, wpath[i], 1023); wf[i] = NULL; break; }
	pthread_mutex_unlock(&mu);
	if (p[0]) {
		int e = decide("write_close", p);
		logop("write_close", p, e != 0);
		if (e) {
			fflush(f);
			int fd = fileno(f);
			off_t sz = lseek(fd, 0, SEEK_END);
			if (ftruncate(fd, sz / 2) != 0) {}
			real(f);
			errno = e;
			return EOF;
		}
	}
	return real(f);
}

int rename(const char *a, const char *b) {
	static int (*real)(const char *, const char *) = NULL;
	if (!real) real = dlsym(RTLD_NEXT, "rename");
	if (watched(a) || watched(b)) {
		int e = decide("rename_src", a);
		if (!e) e = decide("rename_dst", b);
		logop("rename", a, e != 0);
		if (e) { errno = e; return -1; }
	}
	return real(a, b);
}

static int unl(const char *a, int (*real)(const char *)) {
	if (watched(a) && access(a, F_OK) == 0) {
		int e = decide("unlink", a);
		logop("unlink", a, e != 0);
		if (e) { errno = e; return -1; }
	}
	return real(a);
}
int unlink(const char *a) { static int (*real)(const char *) = NULL; if (!real) real = dlsym(RTLD_NEXT, "unlink"); return unl(a, real); }
int remove(const char *a) { static int (*real)(const char *) = NULL; if (!real) real = dlsym(RTLD_NEXT, "remove"); return unl(a, real); }
