// C201 snapshot shim (Claude 2). LD_PRELOAD library that copies the save folder
// just BEFORE every file-system mutation inside it, so one process can replay
// every crash point of a production call without restarting Godot.
// Method follows opus/O011-6762a034 tools/opus/o011/crashfs.c (count fclose of a
// write stream, rename, unlink/remove); this one records instead of killing.
//   C201_WATCH   substring of the paths to watch (the private save folder name)
//   C201_SNAP    output folder; recording happens only while <C201_SNAP>/ARMED exists
// Each mutation N writes <C201_SNAP>/<N>/<every regular file of the mutated folder>
// and appends "N\tkind\tpath\tpath2" to <C201_SNAP>/log.txt.
// Build: gcc -shared -fPIC -O2 -o /tmp/c201/snapfs.so tools/claude2/c201/snapfs.c -ldl
#define _GNU_SOURCE
#include <dlfcn.h>
#include <dirent.h>
#include <fcntl.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER;
static int op_n = 0;
#define MAXF 64
static FILE *wf[MAXF];
static char wpath[MAXF][1024];

static int watched(const char *p) {
	const char *w = getenv("C201_WATCH");
	return p && w && *w && strstr(p, w) != NULL;
}

static int armed(char *out, size_t n) {
	const char *o = getenv("C201_SNAP");
	if (!o || !*o) return 0;
	char flag[1100];
	snprintf(flag, sizeof flag, "%s/ARMED", o);
	if (access(flag, F_OK) != 0) return 0;
	snprintf(out, n, "%s", o);
	return 1;
}

static void copy_file(const char *src, const char *dst) {
	int in = open(src, O_RDONLY);
	if (in < 0) return;
	int out = open(dst, O_WRONLY | O_CREAT | O_TRUNC, 0644);
	if (out >= 0) {
		char buf[65536];
		ssize_t r;
		while ((r = read(in, buf, sizeof buf)) > 0) { ssize_t w = write(out, buf, (size_t)r); (void)w; }
		close(out);
	}
	close(in);
}

static void step(const char *kind, const char *a, const char *b) {
	char out[1024];
	if (!armed(out, sizeof out)) return;
	pthread_mutex_lock(&mu);
	op_n++;
	char dir[1024];
	snprintf(dir, sizeof dir, "%s", a);
	char *slash = strrchr(dir, '/');
	if (slash) *slash = 0;
	char snap[1200];
	snprintf(snap, sizeof snap, "%s/%d", out, op_n);
	mkdir(snap, 0755);
	DIR *d = opendir(dir);
	if (d) {
		struct dirent *e;
		while ((e = readdir(d))) {
			char src[2400], dst[2400];
			struct stat st;
			snprintf(src, sizeof src, "%s/%s", dir, e->d_name);
			if (stat(src, &st) != 0 || !S_ISREG(st.st_mode)) continue;
			snprintf(dst, sizeof dst, "%s/%s", snap, e->d_name);
			copy_file(src, dst);
		}
		closedir(d);
	}
	char lp[1100], line[2600];
	snprintf(lp, sizeof lp, "%s/log.txt", out);
	int fd = open(lp, O_WRONLY | O_CREAT | O_APPEND, 0644);
	if (fd >= 0) {
		int n = snprintf(line, sizeof line, "%d\t%s\t%s\t%s\n", op_n, kind, a ? a : "", b ? b : "");
		if (n > 0) { ssize_t w = write(fd, line, (size_t)n); (void)w; }
		close(fd);
	}
	pthread_mutex_unlock(&mu);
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
	if (p[0]) step("close-write", p, NULL);
	return real(f);
}

int rename(const char *a, const char *b) {
	static int (*real)(const char *, const char *) = NULL;
	if (!real) real = dlsym(RTLD_NEXT, "rename");
	if (watched(a) || watched(b)) step("rename", a, b);
	return real(a, b);
}

int unlink(const char *a) {
	static int (*real)(const char *) = NULL;
	if (!real) real = dlsym(RTLD_NEXT, "unlink");
	if (watched(a) && access(a, F_OK) == 0) step("unlink", a, NULL);
	return real(a);
}

int remove(const char *a) {
	static int (*real)(const char *) = NULL;
	if (!real) real = dlsym(RTLD_NEXT, "remove");
	if (watched(a) && access(a, F_OK) == 0) step("remove", a, NULL);
	return real(a);
}
