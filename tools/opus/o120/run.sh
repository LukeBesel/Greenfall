#!/usr/bin/env bash
# O120 · release regression suite from confirmed Opus counterexamples. Commands only (no CI).
#
#   tools/opus/o120/run.sh check  [DIR]     run the suite on checkout DIR (default: this repo); exit 1 if any case fails
#   tools/opus/o120/run.sh repeat N [DIR]   run `check` N times: per-run wall time, median, identical-results check
#   tools/opus/o120/run.sh prove            in a disposable worktree of HEAD: base (expect cases to fail), every fix
#                                           applied (expect all pass), then each fix reverted alone (expect only its
#                                           case to fail) and two case-only asset edits (expect C09 to fail)
#
# Env: GODOT (default: godot on PATH), IMPORT_CACHE (a .godot import cache to copy into the disposable worktree;
# default: DIR/.godot of this repo), O120_TMP (scratch, default mktemp), XDG_* are set to scratch dirs per run.
# Writes nothing in DIR except Godot's own .godot cache updates and user:// data under the scratch XDG dirs.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
GODOT="${GODOT:-godot}"
TMP="${O120_TMP:-$(mktemp -d /tmp/o120.XXXXXX)}"
mkdir -p "$TMP"
O112_SHA=a66f12c0

log() { printf '%s\n' "$*" >&2; }

o112_tools() {  # materialize O112's static scanners (pinned SHA) outside any checkout
	local d="$TMP/o112"
	if [ ! -s "$d/scan_paths.py" ]; then
		mkdir -p "$d"
		git -C "$REPO" cat-file -e "$O112_SHA^{commit}" 2>/dev/null || git -C "$REPO" fetch -q origin opus/O112-6762a034 || true
		for f in scan_paths.py casefold_ids.py; do
			git -C "$REPO" show "$O112_SHA:tools/opus/o112/$f" > "$d/$f" 2>/dev/null || rm -f "$d/$f"
		done
	fi
	[ -s "$d/scan_paths.py" ] && [ -s "$d/casefold_ids.py" ]
}

static_checks() {  # $1 checkout, $2 out file: "C09<TAB>PASS|FAIL<TAB>detail"
	local dir="$1" out="$2" a b
	if ! o112_tools; then printf 'C09\tFAIL\tO112 scanners unavailable (fetch opus/O112-6762a034)\n' > "$out"; return; fi
	(cd "$TMP" && python3 -I "$TMP/o112/scan_paths.py" "$dir" > "$TMP/scan_paths.out" 2>&1); a=$?
	(cd "$TMP" && python3 -I "$TMP/o112/casefold_ids.py" "$dir" > "$TMP/casefold_ids.out" 2>&1); b=$?
	if [ $a -eq 0 ] && [ $b -eq 0 ]; then printf 'C09\tPASS\tscan_paths=0,casefold_ids=0\n' > "$out"
	else printf 'C09\tFAIL\tscan_paths=%d,casefold_ids=%d\n' $a $b > "$out"; fi
}

# check DIR TAG -> prints the per-case table, writes $TMP/TAG.{xml,log,sum}; returns 1 on any FAIL
check() {
	local dir="${1:-$REPO}" tag="${2:-check}" x="$TMP/xdg/${2:-check}" t0 t1
	rm -rf "$x"; mkdir -p "$x/data" "$x/cache" "$x/config"
	rm -f "$TMP/$tag.xml"
	t0=$(date +%s.%N)
	(cd "$dir" && XDG_DATA_HOME="$x/data" XDG_CACHE_HOME="$x/cache" XDG_CONFIG_HOME="$x/config" \
		timeout 300 "$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_opus_120.gd \
		-gexit -gjunit_xml_file="$TMP/$tag.xml" > "$TMP/$tag.log" 2>&1)
	static_checks "$dir" "$TMP/$tag.static"
	t1=$(date +%s.%N)
	if [ ! -s "$TMP/$tag.xml" ]; then log "no JUnit output (see $TMP/$tag.log)"; echo "WALL $(echo "$t1 - $t0" | bc)"; return 2; fi
	python3 -I "$HERE/summarize.py" "$TMP/$tag.xml" "$TMP/$tag.static" > "$TMP/$tag.sum"
	echo "WALL $(echo "$t1 - $t0" | bc)" >> "$TMP/$tag.sum"
	cat "$TMP/$tag.sum"
	! grep -q $'\tFAIL\t' "$TMP/$tag.sum"
}

status_of() { awk -F'\t' -v c="$1" '$1==c {print $2}' "$TMP/$2.sum"; }

cases() { grep -v '^#' "$HERE/cases.tsv"; }

prove() {
	local wt="$TMP/wt" ok=1 c src sha sev fix bexp summ st want
	git -C "$REPO" worktree add -q --detach "$wt" HEAD || return 2
	cp -a "${IMPORT_CACHE:-$REPO/.godot}" "$wt/.godot" 2>/dev/null || log "no import cache copied: first run imports (slow)"
	# 0. Which fixes are already in the tree? absent -> apply; present -> base cannot be shown, mutation still can.
	declare -A state
	while IFS=$'\t' read -r c src sha sev fix bexp summ; do
		[ "$fix" = "-" ] && continue
		if git -C "$wt" apply --check "$HERE/$fix" 2>/dev/null; then state[$c]=absent
		elif git -C "$wt" apply -R --check "$HERE/$fix" 2>/dev/null; then state[$c]=present
		else state[$c]=conflict; ok=0; log "$c: $fix neither applies nor reverts here (rebase the diff)"; fi
	done < <(cases)
	echo "== base (HEAD $(git -C "$wt" rev-parse --short HEAD))"
	check "$wt" base > /dev/null
	while IFS=$'\t' read -r c src sha sev fix bexp summ; do
		st=$(status_of "$c" base); want="$bexp"
		[ "${state[$c]:-}" = present ] && want=PASS
		printf '%s %s base=%s want=%s %s\n' "$c" "$src" "$st" "$want" "$([ "$st" = "$want" ] && echo ok || echo MISMATCH)"
		[ "$st" = "$want" ] || ok=0
	done < <(cases)
	echo "== all fixes applied"
	while IFS=$'\t' read -r c src sha sev fix bexp summ; do
		[ "${state[$c]:-}" = absent ] && git -C "$wt" apply "$HERE/$fix"
	done < <(cases)
	check "$wt" fixed > /dev/null || true
	while IFS=$'\t' read -r c src sha sev fix bexp summ; do
		st=$(status_of "$c" fixed)
		printf '%s fixed=%s %s\n' "$c" "$st" "$([ "$st" = PASS ] && echo ok || echo MISMATCH)"
		[ "$st" = PASS ] || ok=0
	done < <(cases)
	echo "== reintroduce one defect at a time (revert its fix; all others stay applied)"
	while IFS=$'\t' read -r c src sha sev fix bexp summ; do
		[ "$fix" = "-" ] && continue
		[ "${state[$c]}" = conflict ] && continue
		git -C "$wt" apply -R "$HERE/$fix"
		check "$wt" "mut_$c" > /dev/null || true
		git -C "$wt" apply "$HERE/$fix"
		local others
		others=$(awk -F'\t' -v c="$c" '$1 ~ /^C[0-9]/ && $1!=c && $2!="PASS" {print $1}' "$TMP/mut_$c.sum" | tr '\n' ' ')
		st=$(status_of "$c" "mut_$c")
		printf '%s reverted: %s=%s others_failing=[%s] %s\n' "$c" "$c" "$st" "$others" \
			"$([ "$st" = FAIL ] && [ -z "$others" ] && echo caught || echo MISSED)"
		[ "$st" = FAIL ] && [ -z "$others" ] || ok=0
	done < <(cases)
	echo "== C09 asset-path mutations (case-only edits an editor on macOS/Windows accepts)"
	local m
	for m in "planet/sites/outpost_pad.gd|s#res://art/models/outpost/outpost_pad.glb#res://art/models/outpost/Outpost_pad.glb#" \
	         "planet/planets/tidewell/tidewell.json|0,/\"Barrel_01\"/s//\"barrel_01\"/"; do
		local f="${m%%|*}" expr="${m#*|}"
		sed -i "$expr" "$wt/$f"
		static_checks "$wt" "$TMP/mut_C09.static"
		git -C "$wt" checkout -q -- "$f"
		st=$(cut -f2 "$TMP/mut_C09.static")
		printf 'C09 %s: %s (%s) %s\n' "$f" "$st" "$(cut -f3 "$TMP/mut_C09.static")" "$([ "$st" = FAIL ] && echo caught || echo MISSED)"
		[ "$st" = FAIL ] || ok=0
	done
	git -C "$wt" checkout -q -- . && git -C "$REPO" worktree remove --force "$wt"
	echo "== prove: $([ $ok = 1 ] && echo OK || echo PROBLEMS) (logs in $TMP)"
	[ $ok = 1 ]
}

repeat() {
	local n="${1:-3}" dir="${2:-$REPO}" i sigs="" walls=""
	for i in $(seq 1 "$n"); do
		check "$dir" "rep$i" > /dev/null
		sigs="$sigs $(awk -F'\t' '$1=="SIG"{print $2}' "$TMP/rep$i.sum")"
		walls="$walls $(awk '$1=="WALL"{print $2}' "$TMP/rep$i.sum")"
		printf 'run %d: wall %ss sig %s fails [%s]\n' "$i" "$(awk '$1=="WALL"{print $2}' "$TMP/rep$i.sum")" \
			"$(awk -F'\t' '$1=="SIG"{print $2}' "$TMP/rep$i.sum")" "$(awk -F'\t' '$2=="FAIL"{print $1}' "$TMP/rep$i.sum" | tr '\n' ' ')"
	done
	printf 'median wall: %s s\n' "$(printf '%s\n' $walls | sort -g | awk '{a[NR]=$1} END {print (NR%2 ? a[(NR+1)/2] : (a[NR/2]+a[NR/2+1])/2)}')"
	[ "$(printf '%s\n' $sigs | sort -u | wc -l)" = 1 ] && echo "repeatable: identical results in all $n runs" || { echo "NOT repeatable"; return 1; }
}

case "${1:-}" in
	check) check "${2:-$REPO}" check ;;
	repeat) repeat "${2:-3}" "${3:-$REPO}" ;;
	prove) prove ;;
	*) sed -n '2,13p' "${BASH_SOURCE[0]}"; exit 2 ;;
esac
