extends RefCounted
## [F226] A pick rule for a small collection. Same shape as Tunes._weighted (pool, recent, rng,
## weight) so it can stand in for it. Two differences, both about what "recent" means:
##
## 1. Only songs that are in the pool count. A scratched disc, a story song or the intro's score
##    in the newest slot no longer hides the permanent song heard just before it, so that song
##    cannot come straight back.
## 2. `remembered` (optional) is the last permanent song heard before this deck existed (the
##    last session). With it a new session cannot open on the song the last one ended on.
##
## How many recent songs are left out is unchanged: max(1, pool / 2). With three songs that is
## one, so the next song is still a free choice between the other two. Not wired in.


static func pick(pool: Array[String], recent: Array, rng: RandomNumberGenerator, w: Callable, remembered: String = "") -> String:
	if pool.is_empty():
		return ""
	var cand: Array[String] = pool.duplicate()
	var depth_limit: int = maxi(1, int(pool.size() / 2.0))
	var seen: Array[String] = []
	for i: int in range(recent.size() - 1, -1, -1):
		var id: String = str(recent[i])
		if id in pool and not (id in seen):
			seen.append(id)
	if seen.is_empty() and remembered != "" and remembered in pool:
		seen.append(remembered)
	for depth: int in mini(depth_limit, seen.size()):
		if cand.size() <= 1:
			break
		cand.erase(seen[depth])
	var total: float = 0.0
	for id: String in cand:
		total += maxf(0.0, float(w.call(id)))
	if total <= 0.0:
		return cand[rng.randi_range(0, cand.size() - 1)]
	var r: float = rng.randf() * total
	for id: String in cand:
		r -= maxf(0.0, float(w.call(id)))
		if r <= 0.0:
			return id
	return cand[cand.size() - 1]
