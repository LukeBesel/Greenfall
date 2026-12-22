// [f168] LD_PRELOAD shim for the id comparison (tools/fable/f168/compare.py).
//   F168_SHUFFLE=<seed>   every directory listing comes back in a seeded random order
//   F168_NUMERIC=<locale> the process's number formatting locale is forced (decimal comma),
//                         and stays forced when the program sets its own locale
// Build: gcc -shared -fPIC -O2 -o perturb.so perturb.c -ldl
#define _GNU_SOURCE
#include <dirent.h>
#include <dlfcn.h>
#include <locale.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define MAX_DIRS 64
typedef struct { DIR *dir; struct dirent64 *items; int count, next; } Listing;
static Listing listings[MAX_DIRS];
static __thread int inside = 0;

static struct dirent64 *(*real_readdir64)(DIR *) = 0;
static int (*real_closedir)(DIR *) = 0;
static char *(*real_setlocale)(int, const char *) = 0;

static uint64_t rng_state = 0;
static uint64_t next_random(void) {
	rng_state ^= rng_state << 13; rng_state ^= rng_state >> 7; rng_state ^= rng_state << 17;
	return rng_state;
}

static void force_numeric(void) {
	const char *want = getenv("F168_NUMERIC");
	if (want && *want && real_setlocale) real_setlocale(LC_NUMERIC, want);
}

__attribute__((constructor)) static void start(void) {
	real_readdir64 = dlsym(RTLD_NEXT, "readdir64");
	real_closedir = dlsym(RTLD_NEXT, "closedir");
	real_setlocale = dlsym(RTLD_NEXT, "setlocale");
	const char *seed = getenv("F168_SHUFFLE");
	rng_state = seed && *seed ? strtoull(seed, 0, 10) * 0x9E3779B97F4A7C15ULL + 1 : 0;
	force_numeric();
}

char *setlocale(int category, const char *locale) {
	char *out = real_setlocale(category, locale);
	force_numeric();
	return out;
}

static Listing *listing_of(DIR *dir, int make) {
	Listing *free_slot = 0;
	for (int i = 0; i < MAX_DIRS; i++) {
		if (listings[i].dir == dir) return &listings[i];
		if (!listings[i].dir && !free_slot) free_slot = &listings[i];
	}
	if (!make || !free_slot) return 0;
	int cap = 64, n = 0;
	struct dirent64 *items = malloc(cap * sizeof *items), *e;
	while ((e = real_readdir64(dir))) {
		if (n == cap) { cap *= 2; items = realloc(items, cap * sizeof *items); }
		items[n++] = *e;
	}
	for (int i = n - 1; i > 0; i--) {
		int j = (int)(next_random() % (uint64_t)(i + 1));
		struct dirent64 t = items[i]; items[i] = items[j]; items[j] = t;
	}
	free_slot->dir = dir; free_slot->items = items; free_slot->count = n; free_slot->next = 0;
	return free_slot;
}

struct dirent64 *readdir64(DIR *dir) {
	if (!rng_state || inside) return real_readdir64(dir);
	inside = 1;
	Listing *l = listing_of(dir, 1);
	inside = 0;
	if (!l) return real_readdir64(dir);
	return l->next < l->count ? &l->items[l->next++] : 0;
}

struct dirent *readdir(DIR *dir) { return (struct dirent *)readdir64(dir); }

int closedir(DIR *dir) {
	Listing *l = listing_of(dir, 0);
	if (l) { free(l->items); l->dir = 0; l->items = 0; }
	return real_closedir(dir);
}
