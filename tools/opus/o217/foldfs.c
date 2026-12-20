// O217 simulated case-insensitive, normalization-insensitive file system (LD_PRELOAD).
// Models the default NTFS / APFS behaviour under $FOLDFS_ROOT: a name is looked up ignoring
// ASCII and Latin-1 case and NFC/NFD form (precomposed Latin-1 letters vs base + combining
// mark), and a new entry keeps the case it was created with (case-preserving). With
// FOLDFS_NFD=1 new names are stored decomposed (HFS+ style), so a directory listing returns
// NFD where the program wrote NFC.
// Hooks every path call Godot 4.7.2's Linux binary imports: __xstat64, access, fopen(64),
// open(64), mkdir, opendir, realpath, remove, rename, rmdir, unlink, chdir.
// $FOLDFS_LOG: one line per path that resolved to an entry with a different spelling.
// Build: gcc -shared -fPIC -O1 -o foldfs.so foldfs.c -ldl
#define _GNU_SOURCE
#include <dlfcn.h>
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

#define PM 4096
static int (*r_xstat)(int, const char *, struct stat64 *);
static int (*r_stat)(const char *, struct stat64 *);
static DIR *(*r_opendir)(const char *);
static struct dirent64 *(*r_readdir)(DIR *);
static int (*r_closedir)(DIR *);

static void init(void) {
	if (!r_xstat) r_xstat = dlsym(RTLD_NEXT, "__xstat64");
	if (!r_stat) r_stat = dlsym(RTLD_NEXT, "stat64");
	if (!r_opendir) r_opendir = dlsym(RTLD_NEXT, "opendir");
	if (!r_readdir) r_readdir = dlsym(RTLD_NEXT, "readdir64");
	if (!r_closedir) r_closedir = dlsym(RTLD_NEXT, "closedir");
}
static const char *root(void) { const char *r = getenv("FOLDFS_ROOT"); return r ? r : ""; }

// Latin-1 letters U+00C0..U+00FF -> base letter + combining mark (0 = none / not a letter).
static void decomp(unsigned cp, char *base, unsigned *mark) {
	static const char *b = "AAAAAAACEEEEIIIIDNOOOOOxOUUUUYTsaaaaaaaceeeeiiiidnooooo/ouuuuyty";
	static const unsigned m[64] = {0x300,0x301,0x302,0x303,0x308,0x30A,0,0x327,0x300,0x301,0x302,0x308,0x300,0x301,0x302,0x308,
		0,0x303,0x300,0x301,0x302,0x303,0x308,0,0,0x300,0x301,0x302,0x308,0x301,0,0,
		0x300,0x301,0x302,0x303,0x308,0x30A,0,0x327,0x300,0x301,0x302,0x308,0x300,0x301,0x302,0x308,
		0,0x303,0x300,0x301,0x302,0x303,0x308,0,0,0x300,0x301,0x302,0x308,0x301,0,0x308};
	*base = 0; *mark = 0;
	if (cp >= 0xC0 && cp <= 0xFF && m[cp - 0xC0]) { *base = b[cp - 0xC0]; *mark = m[cp - 0xC0]; }
}
static int put_cp(char *o, unsigned cp) {
	if (cp < 0x80) { o[0] = (char)cp; return 1; }
	if (cp < 0x800) { o[0] = (char)(0xC0 | (cp >> 6)); o[1] = (char)(0x80 | (cp & 0x3F)); return 2; }
	o[0] = (char)(0xE0 | (cp >> 12)); o[1] = (char)(0x80 | ((cp >> 6) & 0x3F)); o[2] = (char)(0x80 | (cp & 0x3F)); return 3;
}
// NFD (Latin-1 subset) of a name; lower = also fold case.
static void nfd(const char *s, char *o, size_t n, int lower) {
	size_t j = 0;
	for (size_t i = 0; s[i] && j + 8 < n;) {
		unsigned char c = (unsigned char)s[i];
		if (c == 0xC3 && s[i + 1]) {
			unsigned cp = 0xC0 | ((unsigned char)s[i + 1] & 0x3F);
			char base; unsigned mark;
			decomp(cp, &base, &mark);
			if (base) {
				o[j++] = lower ? (char)((base >= 'A' && base <= 'Z') ? base + 32 : base) : base;
				j += put_cp(o + j, mark);
				i += 2;
				continue;
			}
			if (lower && cp >= 0xC0 && cp <= 0xDE && cp != 0xD7) cp += 0x20;
			j += put_cp(o + j, cp);
			i += 2;
			continue;
		}
		o[j++] = lower && c >= 'A' && c <= 'Z' ? (char)(c + 32) : (char)c;
		i++;
	}
	o[j] = 0;
}
static void logmap(const char *a, const char *b) {
	const char *lp = getenv("FOLDFS_LOG");
	if (!lp) return;
	int fd = open(lp, O_WRONLY | O_CREAT | O_APPEND, 0644);
	if (fd < 0) return;
	dprintf(fd, "%s\t->\t%s\n", a, b);
	close(fd);
}
// Resolve `in` to the spelling stored on disk. Returns `in` when not under the root.
static const char *res(const char *in, char *out) {
	init();
	const char *r = root();
	size_t rl = strlen(r);
	if (!in || !*r || strncmp(in, r, rl) != 0 || (in[rl] != '/' && in[rl] != 0)) return in;
	strncpy(out, r, PM - 1); out[PM - 1] = 0;
	const char *p = in + rl;
	int changed = 0;
	while (*p) {
		while (*p == '/') p++;
		if (!*p) break;
		const char *e = strchr(p, '/');
		size_t len = e ? (size_t)(e - p) : strlen(p);
		char comp[1024];
		if (len >= sizeof comp) return in;
		memcpy(comp, p, len); comp[len] = 0;
		size_t ol = strlen(out);
		char cand[PM];
		snprintf(cand, sizeof cand, "%s/%s", out, comp);
		struct stat64 st;
		if (strcmp(comp, ".") && strcmp(comp, "..") && r_stat(cand, &st) != 0) {
			char want[1024], have[1024];
			nfd(comp, want, sizeof want, 1);
			DIR *d = r_opendir(out);
			int found = 0;
			if (d) {
				struct dirent64 *de;
				while ((de = r_readdir(d))) {
					nfd(de->d_name, have, sizeof have, 1);
					if (strcmp(have, want) == 0) { snprintf(comp, sizeof comp, "%s", de->d_name); found = 1; changed = 1; break; }
				}
				r_closedir(d);
			}
			if (!found && getenv("FOLDFS_NFD") && atoi(getenv("FOLDFS_NFD"))) {
				char dn[1024];
				nfd(comp, dn, sizeof dn, 0);
				if (strcmp(dn, comp)) { snprintf(comp, sizeof comp, "%s", dn); changed = 1; }
			}
		}
		if (ol + 1 + strlen(comp) >= PM) return in;
		out[ol] = '/'; strcpy(out + ol + 1, comp);
		p += len;
	}
	if (changed) logmap(in, out);
	return out;
}

#define REAL(T, n, ...) static T (*real)(__VA_ARGS__) = NULL; if (!real) real = dlsym(RTLD_NEXT, n)
int __xstat64(int v, const char *p, struct stat64 *b) { char o[PM]; init(); return r_xstat(v, res(p, o), b); }
int access(const char *p, int m) { REAL(int, "access", const char *, int); char o[PM]; return real(res(p, o), m); }
FILE *fopen64(const char *p, const char *m) { REAL(FILE *, "fopen64", const char *, const char *); char o[PM]; return real(res(p, o), m); }
FILE *fopen(const char *p, const char *m) { REAL(FILE *, "fopen", const char *, const char *); char o[PM]; return real(res(p, o), m); }
int open64(const char *p, int f, ...) {
	REAL(int, "open64", const char *, int, ...);
	mode_t md = 0;
	if (f & O_CREAT) { va_list a; va_start(a, f); md = va_arg(a, mode_t); va_end(a); }
	char o[PM]; return real(res(p, o), f, md);
}
int open(const char *p, int f, ...) {
	REAL(int, "open", const char *, int, ...);
	mode_t md = 0;
	if (f & O_CREAT) { va_list a; va_start(a, f); md = va_arg(a, mode_t); va_end(a); }
	char o[PM]; return real(res(p, o), f, md);
}
int mkdir(const char *p, mode_t m) { REAL(int, "mkdir", const char *, mode_t); char o[PM]; return real(res(p, o), m); }
DIR *opendir(const char *p) { char o[PM]; init(); return r_opendir(res(p, o)); }
char *realpath(const char *p, char *b) { REAL(char *, "realpath", const char *, char *); char o[PM]; return real(res(p, o), b); }
int remove(const char *p) { REAL(int, "remove", const char *); char o[PM]; return real(res(p, o)); }
int unlink(const char *p) { REAL(int, "unlink", const char *); char o[PM]; return real(res(p, o)); }
int rmdir(const char *p) { REAL(int, "rmdir", const char *); char o[PM]; return real(res(p, o)); }
int chdir(const char *p) { REAL(int, "chdir", const char *); char o[PM]; return real(res(p, o)); }
int rename(const char *a, const char *b) {
	REAL(int, "rename", const char *, const char *);
	char o1[PM], o2[PM];
	const char *ra = res(a, o1), *rb = res(b, o2);
	// NTFS/APFS: renaming a file to its own name in another case changes its stored case.
	return real(ra, rb);
}
