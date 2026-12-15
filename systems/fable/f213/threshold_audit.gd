extends RefCounted
## [F213] Does a share threshold flip on exactly the right cell? Whole-number truth against the
## game's floating-point comparisons and its percentage texts. Reads the game, changes nothing.
##
## The truth: with n cells that count and a threshold written as a decimal p/q (0.35 = 7/20),
## the threshold is met from k = ceil(n x p / q) clean cells on, and not one cell earlier.

## A decimal threshold as a reduced fraction (four decimals are enough for every value in data/).
static func fraction(th: float) -> Vector2i:
	var p := roundi(th * 10000.0)
	var q := 10000
	var a := p
	var b := q
	while b != 0:
		var t := a % b
		a = b
		b = t
	return Vector2i(p / maxi(a, 1), q / maxi(a, 1))


static func exact_need(n: int, th: float) -> int:
	var f := fraction(th)
	return (n * f.x + f.y - 1) / f.y


## The comparison every share threshold in the game comes down to
## (Bellford._measure_bank, SiteManager.region_clean, Homeward.leave_ready).
static func game_ok(k: int, n: int, th: float, slack: float = 0.0) -> bool:
	return float(k) / maxf(1.0, float(n)) >= th - slack


## Smallest k the game accepts.
static func game_need(n: int, th: float, slack: float = 0.0) -> int:
	var k := maxi(0, exact_need(n, th) - 3)
	while k <= n and not game_ok(k, n, th, slack):
		k += 1
	return k


## Bellford._blocks_needed: the number the goal card shows.
static func card_need(n: int, th: float) -> int:
	return maxi(1, ceili(n * th - 0.00001))


## Over n = 1..n_max: totals where the game flips early (false completion) or late, with the
## first example of each as [n, exact need, game need].
static func sweep(th: float, slack: float, n_max: int) -> Dictionary:
	var out := {"early": 0, "late": 0, "first_early": [], "first_late": [], "card_off": 0}
	for n: int in range(1, n_max + 1):
		var want := exact_need(n, th)
		var got := game_need(n, th, slack)
		if got < want:
			out.early += 1
			if out.first_early.is_empty():
				out.first_early = [n, want, got]
		elif got > want:
			out.late += 1
			if out.first_late.is_empty():
				out.first_late = [n, want, got]
		if card_need(n, th) != maxi(1, want):
			out.card_off += 1
	return out


## The whole-percent text a share is shown as (HUD.fmt_area_pct), as a number.
static func shown_pct(k: int, n: int) -> float:
	return float(HUD.fmt_area_pct(float(k) / maxf(1.0, float(n))).trim_prefix("<"))


## Totals up to n_max where the HUD text already reads the threshold one cell before it is met.
static func display_early(th: float, n_max: int) -> int:
	var bad := 0
	for n: int in range(1, n_max + 1):
		var want := exact_need(n, th)
		if want >= 1 and shown_pct(want - 1, n) >= th * 100.0 - 1e-9:
			bad += 1
	return bad


## The largest "junk left" that the saved cell numbers still count as clean. Cells store 32-bit
## numbers, the field's ledger works in 64 bits: a left between 5% and this value is clean in
## the save and dirty in the ledger.
static func clean_seam() -> float:
	var store := PackedFloat32Array([0.0])
	var lo := 0.05
	var hi := 0.0501
	for i: int in 60:
		var mid := (lo + hi) * 0.5
		store[0] = mid
		if store[0] > SphereCells.CLEAN_LEFT:
			hi = mid
		else:
			lo = mid
	return lo
