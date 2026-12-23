// Save crash tool: an LD_PRELOAD shim that counts file changes (fclose of a written file, rename,
// unlink, remove) under $O011_ROOT. From O011 / O019. Three uses:
//   $O011_CRASH_AT=N      kill the process (exit 86) just before change N
//   $O011_FAIL_FROM=N     with $O011_FAIL=enospc|eacces|held: every change from N on fails (full disk / read-only)
//   $O011_SNAP=DIR        copy the touched top folder under the root to DIR/<folder>/<N> before every
//                         change: one run gives the disk as a kill at every single point leaves it
// $O011_LOG=FILE logs every change. Build: gcc -shared -fPIC -O2 -o crashfs.so tools/save_crash/crashfs.c -ldl
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <pthread.h>
#include <fcntl.h>
#include <sys/types.h>
#include <sys/wait.h>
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

static void snap(const char *path) {
	const char *sd = getenv("O011_SNAP");
	size_t rl = strlen(root());
	if (!sd || strlen(path) <= rl) return;
	const char *c = path + rl;
	while (*c == '/') c++;
	const char *e = strchr(c, '/');
	if (!e) return;
	char from[1200], to[1200], dir[1200];
	snprintf(from, sizeof from, "%s/%.*s", root(), (int)(e - c), c);
	snprintf(dir, sizeof dir, "%s/%.*s", sd, (int)(e - c), c);
	snprintf(to, sizeof to, "%s/%04d", dir, op_n);
	extern char **environ;
	char *env[] = {"PATH=/usr/bin:/bin", NULL};
	(void)environ;
	pid_t pid = fork();
	if (pid == 0) {
		execle("/bin/sh", "sh", "-c", "mkdir -p \"$1\" && cp -a \"$0\" \"$2\"", from, dir, to, NULL, env);
		_exit(127);
	}
	int st;
	waitpid(pid, &st, 0);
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
	snap(a);
	pthread_mutex_unlock(&mu);
}

// True when the op just counted must fail with `kind_ok`.
static int failing(const char *mode) {
	const char *f = getenv("O011_FAIL_FROM");
	const char *k = getenv("O011_FAIL");
	return f && k && atoi(f) > 0 && op_n >= atoi(f) && strcmp(k, mode) == 0;
}

// held: a virus scanner or sync client keeps the .save files themselves open (Windows).
static int saved(const char *p) { size_t n = strlen(p); return n > 5 && strcmp(p + n - 5, ".save") == 0; }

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
		if (failing("eacces") || (failing("held") && (saved(a) || saved(b)))) { logop("FAIL-eacces", a, b); errno = EACCES; return -1; }
	}
	return real(a, b);
}

// The driver starts a new case in the same process.
static int reset(const char *a) { const char *e = a ? strrchr(a, '/') : NULL; return e && watched(a) && strcmp(e, "/reset_ops") == 0; }

int unlink(const char *a) {
	static int (*real)(const char *) = NULL;
	if (!real) real = dlsym(RTLD_NEXT, "unlink");
	if (reset(a)) op_n = 0;
	else if (watched(a) && access(a, F_OK) == 0) {
		step("unlink", a, NULL);
		if (failing("eacces") || (failing("held") && saved(a))) { logop("FAIL-eacces", a, NULL); errno = EACCES; return -1; }
	}
	return real(a);
}

int remove(const char *a) {
	static int (*real)(const char *) = NULL;
	if (!real) real = dlsym(RTLD_NEXT, "remove");
	if (reset(a)) op_n = 0;
	else if (watched(a) && access(a, F_OK) == 0) {
		step("remove", a, NULL);
		if (failing("eacces") || (failing("held") && saved(a))) { logop("FAIL-eacces", a, NULL); errno = EACCES; return -1; }
	}
	return real(a);
}
