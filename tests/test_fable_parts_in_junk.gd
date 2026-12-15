extends GutTest
## Parts found in the junk (no digging): the roll for Lumi's scoop and for the finder robot.
## docs/fable/PARTS_IN_JUNK.md has the pacing tables these rates come from.

const JunkParts := preload("res://systems/fable/parts_in_junk/junk_parts.gd")

var _types: Array = []


func before_all() -> void:
	var f := FileAccess.open("res://data/junk.json", FileAccess.READ)
	_types = (JSON.parse_string(f.get_as_text()) as Dictionary)["types"]


## A scooping session on the game's junk mix: kinds by weight, pieces of each kind's model sizes.
func _session(who: JunkParts.Who, sd: int, units: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var weights := PackedFloat32Array()
	for j: Dictionary in _types:
		weights.append(float(j["weight"]))
	var by_kind: Dictionary = {}
	var vol_kind: Dictionary = {}
	var parts: int = 0
	var taken: float = 0.0
	var finds: Array[int] = []
	while taken < units:
		var j: Dictionary = _types[rng.rand_weighted(weights)]
		# Equal volume of each kind per draw, cut into standard bites, so kinds keep their weight.
		var vol: float = JunkParts.BITE
		var got: int = JunkParts.roll(who, str(j["id"]), vol, rng)
		parts += got
		taken += vol
		finds.append(got)
		by_kind[j["id"]] = int(by_kind.get(j["id"], 0)) + got
		vol_kind[j["id"]] = float(vol_kind.get(j["id"], 0.0)) + vol
	return {"parts": parts, "units": taken, "finds": finds, "by_kind": by_kind, "vol_kind": vol_kind}


func test_every_junk_kind_has_a_rate_and_the_mix_pays_the_tuned_mean() -> void:
	for j: Dictionary in _types:
		assert_true(JunkParts.LUMI_PER_UNIT.has(j["id"]), "%s has its own rate" % j["id"])
	assert_eq(JunkParts.LUMI_PER_UNIT.size(), _types.size(), "no rate for a junk kind that is gone")
	var lumi: float = JunkParts.mean_per_unit(JunkParts.Who.LUMI, _types) * JunkParts.BITE
	var finder: float = JunkParts.mean_per_unit(JunkParts.Who.FINDER, _types) * JunkParts.BITE
	gut.p("Parts for a bite of mixed junk: Lumi %.4f, finder %.4f" % [lumi, finder])
	assert_almost_eq(lumi, JunkParts.LUMI_PER_BITE, JunkParts.LUMI_PER_BITE * 0.01)
	assert_almost_eq(finder, JunkParts.FINDER_PER_BITE, JunkParts.FINDER_PER_BITE * 0.01)


func test_only_lumi_and_the_finder_find_parts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var other: int = 0
	for i: int in 20000:
		var j: Dictionary = _types[i % _types.size()]
		other += JunkParts.roll(JunkParts.Who.OTHER, str(j["id"]), 3.5, rng)
	assert_eq(other, 0, "cleaners, haulers and keepers never find Parts")
	assert_gt(_session(JunkParts.Who.LUMI, 3, 2000.0)["parts"], 0)
	assert_gt(_session(JunkParts.Who.FINDER, 3, 2000.0)["parts"], 0)


func test_measured_rates_match_over_long_sessions() -> void:
	for who: JunkParts.Who in [JunkParts.Who.LUMI, JunkParts.Who.FINDER]:
		var want: float = JunkParts.LUMI_PER_BITE if who == JunkParts.Who.LUMI else JunkParts.FINDER_PER_BITE
		var parts: int = 0
		var units: float = 0.0
		for sd: int in [1, 2, 3, 4, 5]:
			var s := _session(who, sd, 40000.0)
			parts += int(s["parts"])
			units += float(s["units"])
		var per_bite: float = float(parts) / units * JunkParts.BITE
		gut.p("%s: %d Parts in %.0f units = %.4f a bite" % ["Lumi" if who == JunkParts.Who.LUMI else "finder", parts, units, per_bite])
		assert_almost_eq(per_bite, want, want * 0.03)


func test_same_seed_same_finds_and_finds_are_small_and_steady() -> void:
	var a := _session(JunkParts.Who.LUMI, 77, 3000.0)
	var b := _session(JunkParts.Who.LUMI, 77, 3000.0)
	assert_eq(a["finds"], b["finds"], "the roll only uses the generator it is given")
	assert_eq((a["finds"] as Array).max(), 1, "a standard bite never pays more than 1 Part")
	# The first robot's 30 Parts: how many bites it takes, worst of 200 players.
	var worst: int = 0
	var best: int = 1 << 30
	for sd: int in 200:
		var finds: Array = _session(JunkParts.Who.LUMI, 1000 + sd, 400.0)["finds"]
		var have: int = 0
		var bites: int = 0
		for f: int in finds:
			bites += 1
			have += f
			if have >= 30:
				break
		assert_gte(have, 30, "400 units of junk always hold the first robot's 30 Parts")
		worst = maxi(worst, bites)
		best = mini(best, bites)
	gut.p("30 Parts take %d to %d bites over 200 players (mean %.0f)" % [best, worst, 30.0 / JunkParts.LUMI_PER_BITE])
	assert_lt(worst, int(30.0 / JunkParts.LUMI_PER_BITE * 1.8), "no player is far behind the mean")


func test_a_large_piece_pays_its_share() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# A whole television (3.5 units of electronics) against the same junk in standard bites.
	var whole: int = 0
	var bites: int = 0
	for i: int in 20000:
		whole += JunkParts.roll(JunkParts.Who.LUMI, "electronics", 3.5, rng)
		for k: int in 25:
			bites += JunkParts.roll(JunkParts.Who.LUMI, "electronics", 0.14, rng)
	var want: float = 20000.0 * JunkParts.expected(JunkParts.Who.LUMI, "electronics", 3.5)
	assert_almost_eq(float(whole), want, want * 0.02)
	assert_almost_eq(float(bites), want, want * 0.03)
	assert_eq(JunkParts.roll(JunkParts.Who.LUMI, "metal", 0.0, rng), 0)
	assert_eq(JunkParts.roll(JunkParts.Who.LUMI, "metal", -1.0, rng), 0)
