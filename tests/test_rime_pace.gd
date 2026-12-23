extends GutTest
## [rime-pace] The pacing rules Rime's numbers were tuned to (planet/planets/rime/PACING_RIME.md).
## Data only: Rime's own files (data/planets/rime/) over the shared far-hub block (data/hub.json),
## merged the way Hub.far_cfg() does. Measured with the autoplay bot on 23 Dec 2026; if a rule here
## fails after a deliberate change, measure again before changing the rule.

const DIR: String = "res://data/planets/rime/"
## Planet % the bot had when base 4 woke (long card, run 9: 1.6%). A percent step before base 5 above this
## plus a little is a wait with nothing on the card.
const PCT_AT_BASE_4: float = 0.016
## Hexes the arrival crew had cleaned when base 3 woke (run 2: 322).
const HEXES_AT_BASE_3: int = 322
## Ice a minute the bot earned with n far bases awake: all it earned between two wakes over the minutes
## between them (long card, run 9, crew_work 0.7).
const INCOME: Array[float] = [770.0, 1840.0, 2980.0, 5300.0, 16500.0, 25900.0, 41400.0, 171000.0, 610000.0, 1440000.0]


func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	assert_not_null(f, path)
	if f == null:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	assert_true(v is Dictionary, path + " parses")
	return v if v is Dictionary else {}


func _far_cfg() -> Dictionary:
	var c: Dictionary = (_json("res://data/hub.json").get("far_hub", {}) as Dictionary).duplicate()
	c.merge(_json(DIR + "homeward.json").get("far_hub", {}) as Dictionary, true)
	return c


## Hub.far_cost(n) for Rime, without a running planet.
func _wake(n: int) -> Dictionary:
	var c: Dictionary = _far_cfg()
	var ov: Variant = (c.get("cost_override", {}) as Dictionary).get(str(n))
	if ov is Dictionary:
		return ov
	var out: Dictionary = {}
	for k: String in c["cost_base"]:
		out[k] = Hub.nice(float(c["cost_base"][k]) * pow(float((c["cost_growth"] as Dictionary).get(k, 1.0)), float(n)))
	return out


func _step(id: String) -> Dictionary:
	for s: Dictionary in _json(DIR + "route.json").get("objectives", []):
		if str(s.get("id", "")) == id:
			return s
	return {}


func _main_path() -> int:
	return int((_json(DIR + "planet.json").get("hub_defaults", {}) as Dictionary).get("main_path", 6))


func test_the_kit_is_listed_once_and_pays_for_the_first_steps() -> void:
	var f := FileAccess.open(DIR + "homeward.json", FileAccess.READ)
	assert_eq(f.get_as_text().count("\"robot_tier\""), 1, "robot levels are listed once: a second list would replace the first")
	var kit: Dictionary = _json(DIR + "homeward.json").get("arrival", {})
	var heater: Dictionary = {}
	for u: Dictionary in _json("res://data/upgrades.json").get("upgrades", []):
		if str(u.get("id", "")) == "heater":
			heater = u
	assert_false(heater.is_empty(), "the Heater is an upgrade")
	assert_gte(float(kit.get("cubes", 0.0)), float(heater.get("base_cost", 0.0)) + float(_wake(0).get("cubes", 0.0)),
		"the landing Ice covers the Heater and the first base")
	assert_gte(float(kit.get("parts", 0.0)), float(_wake(0).get("parts", 0.0)), "the landing Parts cover the first base")


## Every woken base multiplies what a bale sells for by sell_growth, so prices that grow by the same factor
## cost the same minutes of work at every base (fewer as the crew grows): no wall, and no pocket change.
func test_wake_prices_keep_step_with_sales() -> void:
	var c: Dictionary = _far_cfg()
	var sell: float = float(c.get("sell_growth", 1.0))
	var ov: Dictionary = c.get("cost_override", {})
	assert_true(ov.is_empty(), "one curve for all the bases; Verdance's 200K for the fifth far base is not inherited")
	for n: int in range(1, _main_path() - 1):
		var a: Dictionary = _wake(n - 1)
		var b: Dictionary = _wake(n)
		var grow: float = float(b["cubes"]) / float(a["cubes"])
		assert_gt(grow, sell * 0.8, "wake %d follows the sales" % (n + 2))
		assert_lt(grow, sell * 1.0, "wake %d: a little under the sales, for a crew that has run out of dirty land at home" % (n + 2))
		assert_gt(float(b["parts"]), float(a["parts"]), "wake %d asks for a few more Parts" % (n + 2))


func test_every_wake_is_a_few_minutes_of_income() -> void:
	for n: int in range(0, _main_path() - 1):
		var income: float = INCOME[mini(n, INCOME.size() - 1)]
		var minutes: float = float(_wake(n).get("cubes", 0.0)) / income
		assert_lte(minutes, 5.0, "wake %d is a few minutes of the income measured at that stage (%.1f min)" % [n + 2, minutes])
		assert_gte(minutes, 0.25, "wake %d is not pocket change (%.1f min)" % [n + 2, minutes])
		assert_lte(float(_wake(n).get("parts", 0.0)), 200.0, "wake %d asks for Parts a base's ground gives" % (n + 2))


func test_gifts_never_pay_the_next_wake() -> void:
	var hubs: Array = _json(DIR + "planet.json").get("hubs", [])
	for h: Dictionary in hubs:
		var order: int = int(h.get("order", 0))
		var ice: float = float((h.get("gift", {}) as Dictionary).get("cubes", 0.0))
		if order < 2 or order >= _main_path() or ice <= 0.0:
			continue
		# Base `order` is the (order - 1)th far base: the next wake is _wake(order - 1).
		assert_lt(ice, float(_wake(order - 1).get("cubes", 0.0)), "%s's gift is less than the next base costs" % str(h.get("id", "")))


func test_the_frost_plow_is_cheaper_than_the_step_before_it() -> void:
	var plow: Dictionary = {}
	for r: Dictionary in _json("res://data/robots.json").get("types", []):
		if str(r.get("id", "")) == "frost_plow":
			plow = r
	assert_false(plow.is_empty(), "the Frost Plow is a robot")
	var base3: Dictionary = {}
	for l: Dictionary in _json("res://data/hub.json").get("levels", []):
		if int(l.get("level", 0)) == 3:
			base3 = l.get("cost", {})
	assert_lt(float(plow.get("cost", 0.0)), float(base3.get("cubes", 0.0)), "the plow costs less Ice than base level 3, the step before it")
	assert_lte(float(plow.get("parts", 0.0)), float((_json(DIR + "homeward.json").get("arrival", {}) as Dictionary).get("parts", 0.0)) * 0.25,
		"the plow's Parts are a small share of the landing kit")
	var ids: Array[String] = []
	for s: Dictionary in _json(DIR + "route.json").get("objectives", []):
		ids.append(str(s.get("id", s.get("hub", s.get("hubs", "")))))
	assert_eq(ids.find("rime_plow"), ids.find("rime_base3") + 1, "the plow follows base level 3 (a crew slot for it)")


func test_percent_steps_fit_the_measured_climb() -> void:
	var leave: float = float((_json(DIR + "homeward.json").get("leave", {}) as Dictionary).get("pct", 0.0))
	assert_almost_eq(float(_step("rime_exit").get("target", 0.0)), leave, 0.0001, "the card's last step is the leave point")
	var pipes: float = float(_step("rime_pipes").get("target", 0.0))
	assert_lt(pipes, leave, "the middle percent step comes before the leave point")
	assert_lte(pipes, PCT_AT_BASE_4 + 0.02, "the percent step before base 5 is near where the planet is by then (1.6% measured when base 4 woke)")
	assert_true(str(_step("rime_pipes").get("text", "")).contains("%d%%" % roundi(pipes * 100.0)), "the card says the percent it asks for")


## "Clean 400 hexes on Rime" (rime_hex25) was dropped: the arrival crew had cleaned 322 hexes by base
## 3 and 502 when the step showed, so it was always done on arrival. A count step after the landing
## cannot be a real step for a crew this size; the percent steps carry the middle of the card.
func test_no_hex_count_step_after_the_landing() -> void:
	for s: Dictionary in _json(DIR + "route.json").get("objectives", []):
		assert_ne(str(s.get("id", "")), "rime_hex25", "the retired id is not used again")
		if str(s.get("key", "")) == "hexes_cleaned":
			assert_lt(int(s.get("target", 0)), 10, "%s: only the landing step counts hexes (the crew has %d by base 3)" % [str(s.get("id", "")), HEXES_AT_BASE_3])

## A woken base clears land by itself while Lumi is elsewhere (planet/sites/base_keepers.gd). At the shared
## rate (2.5 hexes a minute and 0.3 more for each robot there) this did 1,230 of the 2,030 hexes to 15%,
## whatever the crew's pace: eleven bases would clean the moon while the player reads the card.
func test_woken_bases_help_but_do_not_do_the_climb() -> void:
	var keep: Dictionary = _far_cfg().get("keep", {})
	var bases: int = _main_path() - 1
	var a_min: float = BaseKeepers.rate(2, 8, keep)
	assert_gt(a_min, 0.0, "a woken base still cleans when Lumi flies on, as WREN says")
	# All ten far bases awake for half of the 280 minutes.
	assert_lt(a_min * bases * 140.0, 2030.0 * 0.4, "the bases do less than half of the way to Anvil")
	assert_true(keep.has_all(["cells_per_min", "per_level", "per_robot", "home"]), "the block replaces the shared one whole")
