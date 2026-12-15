extends RefCounted
## F140. Duplicate protection for a late paint set whose paints differ in rarity.
## A model and its exact numbers only. No such set exists in the game data yet; weights are
## an input. Not wired.
##
## A "find" is one paint drop. Rules compared:
##   naive    draw by weight from the whole set; a paint he owns gives nothing new.
##   exclude  draw by weight from the missing paints only: the set is done in exactly as
##            many finds as it has paints (it forces completion, rarity stops mattering).
##   soft     owned paints keep `soft` of their weight (rarer duplicates, no bound).
##   floor    THE DERIVED RULE. The chance of something new is the missing paints' share of
##            the weight, but never below `floor`; after `cap` duplicates in a row the next
##            find is new for certain. A new paint is drawn by weight from the missing ones.
##            Rarity still decides the order and how long the set takes; the tail is bounded:
##            at most cap duplicates between two new paints, so n paints need at most
##            n * (cap + 1) finds.
## Saved state for `floor`: the owned set (the Locker has it) and one streak counter.

const NAIVE := "naive"
const EXCLUDE := "exclude"
const SOFT := "soft"
const FLOOR := "floor"


## Chance that the next find is a new paint.
static func p_new(weights: PackedFloat32Array, owned_mask: int, streak: int, rule: String, floor_p: float = 0.35, cap: int = 4, soft: float = 0.25) -> float:
	var missing := 0.0
	var have := 0.0
	for i: int in weights.size():
		if owned_mask & (1 << i):
			have += weights[i]
		else:
			missing += weights[i]
	if missing <= 0.0:
		return 0.0
	match rule:
		EXCLUDE:
			return 1.0
		SOFT:
			return missing / (missing + have * soft)
		FLOOR:
			if streak >= cap:
				return 1.0
			return maxf(missing / (missing + have), floor_p)
	return missing / (missing + have)


## One find. Returns the paint's index, or -1 for a duplicate (the caller pays its
## fallback). `state` = {"streak": int} is updated. The roll depends only on (seed, find
## number), so reloading before a find gives the same find.
static func roll(weights: PackedFloat32Array, owned_mask: int, state: Dictionary, seed_value: int, find_no: int, rule: String = FLOOR, floor_p: float = 0.35, cap: int = 4, soft: float = 0.25) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, "f140 paint set", find_no])
	var p := p_new(weights, owned_mask, int(state.get("streak", 0)), rule, floor_p, cap, soft)
	if p <= 0.0 or rng.randf() >= p:
		state["streak"] = int(state.get("streak", 0)) + 1
		return -1
	var missing := 0.0
	for i: int in weights.size():
		if not (owned_mask & (1 << i)):
			missing += weights[i]
	var at := rng.randf() * missing
	var last := -1
	for i: int in weights.size():
		if owned_mask & (1 << i):
			continue
		last = i
		at -= weights[i]
		if at < 0.0:
			break
	state["streak"] = 0
	return last


## Exact distribution of the number of finds to complete the set (no sampling):
## out[k] = chance the set is complete after exactly k finds, k up to `horizon`.
## Also returns the chance the rarest paint is owned by find k, and the mean.
static func exact(weights: PackedFloat32Array, rule: String, floor_p: float = 0.35, cap: int = 4, soft: float = 0.25, horizon: int = 600) -> Dictionary:
	var n := weights.size()
	var full := (1 << n) - 1
	var streaks := cap + 1 if rule == FLOOR else 1
	var rare := 0
	for i: int in n:
		if weights[i] < weights[rare]:
			rare = i
	# prob[mask * streaks + streak]
	var prob := PackedFloat64Array()
	prob.resize((full + 1) * streaks)
	prob[0] = 1.0
	var done := PackedFloat64Array()
	done.resize(horizon + 1)
	var rare_by := PackedFloat64Array()
	rare_by.resize(horizon + 1)
	var miss_w := PackedFloat32Array()
	miss_w.resize(full + 1)
	for mask: int in full + 1:
		var m := 0.0
		for i: int in n:
			if not (mask & (1 << i)):
				m += weights[i]
		miss_w[mask] = m
	var mean := 0.0
	var finished := 0.0
	for k: int in range(1, horizon + 1):
		var next := PackedFloat64Array()
		next.resize(prob.size())
		for mask: int in full:
			for s: int in streaks:
				var pr := prob[mask * streaks + s]
				if pr <= 0.0:
					continue
				var p := p_new(weights, mask, s, rule, floor_p, cap, soft)
				var dup_s := mini(s + 1, streaks - 1)
				next[mask * streaks + dup_s] += pr * (1.0 - p)
				for i: int in n:
					if mask & (1 << i):
						continue
					next[(mask | (1 << i)) * streaks] += pr * p * weights[i] / miss_w[mask]
		var now := next[full * streaks]
		done[k] = now
		finished += now
		mean += now * k
		next[full * streaks] = 0.0
		var has_rare := finished
		for mask: int in full:
			if mask & (1 << rare):
				for s: int in streaks:
					has_rare += next[mask * streaks + s]
		rare_by[k] = has_rare
		prob = next
		if finished > 0.999999:
			for j: int in range(k + 1, horizon + 1):
				rare_by[j] = 1.0
			break
	return {"done": done, "rare_by": rare_by, "mean": mean, "covered": finished}


## The find by which the chance in `cum`-ulated `dist` reaches q.
static func quantile(dist: PackedFloat64Array, q: float, cumulative: bool = false) -> int:
	var run := 0.0
	for k: int in dist.size():
		run = dist[k] if cumulative else run + dist[k]
		if run >= q:
			return k
	return -1
