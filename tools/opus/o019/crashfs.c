// O019 failure injector (from O011's crash injector).
// $O011_FAIL_FROM=N with $O011_FAIL=enospc|eacces makes every mutation from
// number N on fail instead of crashing: enospc cuts each written file to half
// and fclose returns EOF/ENOSPC (renames and deletes still work, as on a full
// disk); eacces makes rename and unlink return -1/EACCES (a folder turned
// read-only). Counting is the same as the crash mode.
// Original header: LD_PRELOAD shim that counts file-system mutations under
// $O011_ROOT and kills the process (exit 86) just BEFORE mutation number
// $O011_CRASH_AT. Mutations: fclose of a file opened for writing, rename,
// unlink/remove. With O011_CRASH_AT=0 it only logs (to $O011_LOG).
// Build: gcc -shared -fPIC -O2 -o crashfs.so crashfs.c -ldl
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <fcntl.h>
#include <sys/types.h>
#include <errno.h>

static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
static int op_n = 0;
#define MAXF 64
static FILE *wf[MAXF];
static char wpath[MAXF][1024];

static const char *root(void) { const char *r = getenv("O011_ROOT"); return r ? r : ""; }
static int watched(const char *p) { const char *r = root(); return p && *r && strncmp(p, r, strlen(r)) == 0; }

static void logop(const char *kind, const char *a, const char *b) {
	const char *lp = getenv("O011_LOG");
	if (!lp) return;
	int fd = open(lp, O_WRONLY | O_CREAT | O_APPEND, 0644);
	if (fd < 0) return;
	char buf[2600];
	int n = snprintf(buf, sizeof buf, "%d\t%s\t%s\t%s\n", op_n, kind, a ? a : "", b ? b : "");
	if (n > 0) { ssize_t w = write(fd, buf, (size_t)n); (void)w; }
	close(fd);
}

// Returns after counting; exits before the op when it is the chosen one.
// For a close-write, $O011_TEAR=half|zero first flushes the stream and cuts the
// file to half or zero bytes (a torn write: power loss with no fsync).
static FILE *tear_f = NULL;
static void step(const char *kind, const char *a, const char *b) {
	pthread_mutex_lock(&mu);
	op_n++;
	const char *c = getenv("O011_CRASH_AT");
	int at = c ? atoi(c) : 0;
	if (at > 0 && op_n == at) {
		const char *t = getenv("O011_TEAR");
		if (tear_f && t && *t) {
			fflush(tear_f);
			int fd = fileno(tear_f);
			off_t sz = lseek(fd, 0, SEEK_END);
			if (ftruncate(fd, strcmp(t, "zero") == 0 ? 0 : sz / 2) != 0) {}
			logop("TEAR", t, a);
		}
		logop("CRASH-before", kind, a);
		_exit(86);
	}
	logop(kind, a, b);
	pthread_mutex_unlock(&mu);
}

// True when the op just counted must fail with `kind_ok`.
static int failing(const char *mode) {
	const char *f = getenv("O011_FAIL_FROM");
	const char *k = getenv("O011_FAIL");
	return f && k && atoi(f) > 0 && op_n >= atoi(f) && strcmp(k, mode) == 0;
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
		tear_f = f; step("close-write", p, NULL); tear_f = NULL;
		if (failing("enospc")) {
			fflush(f);
			int fd = fileno(f);
			off_t sz = lseek(fd, 0, SEEK_END);
			if (ftruncate(fd, sz / 2) != 0) {}
			logop("FAIL-enospc", p, NULL);
			real(f);
			errno = ENOSPC;
			return EOF;
		}
	}
	return real(f);
}

int rename(const char *a, const char *b) {
	static int (*real)(const char *, const char *) = NULL;
	if (!real) real = dlsym(RTLD_NEXT, "rename");
	if (watched(a) || watched(b)) {
		step("rename", a, b);
		if (failing("eacces")) { logop("FAIL-eacces", a, b); errno = EACCES; return -1; }
	}
	return real(a, b);
}

int unlink(const char *a) {
	static int (*real)(const char *) = NULL;
	if (!real) real = dlsym(RTLD_NEXT, "unlink");
	if (watched(a) && access(a, F_OK) == 0) {
		step("unlink", a, NULL);
		if (failing("eacces")) { logop("FAIL-eacces", a, NULL); errno = EACCES; return -1; }
	}
	return real(a);
}

int remove(const char *a) {
	static int (*real)(const char *) = NULL;
	if (!real) real = dlsym(RTLD_NEXT, "remove");
	if (watched(a) && access(a, F_OK) == 0) {
		step("remove", a, NULL);
		if (failing("eacces")) { logop("FAIL-eacces", a, NULL); errno = EACCES; return -1; }
	}
	return real(a);
}
