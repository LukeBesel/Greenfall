extends GutTest
## O014 (docs/opus/O014.md): an older save meets a planet whose land mask changed.
## The game keeps the saved mask (PlanetData.apply_dict replaces state, water included), and
## the travel progress it earned is a "never lowers" store. These pin both, and measure how
## many cells a small generator change would move between land and water (reported only).

const WATER := PlanetData.State.WATER
const CLEAN := PlanetData.State.CLEAN

var _profile: Dictionary
var _persist: bool
var _cur: int


func before_each() -> void:
	_profile = CradleMode.profile
	_persist = CradleMode.persist
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()


func after_each() -> void:
	CradleMode.profile = _profile
	CradleMode.persist = _persist


func _survey(water: float) -> PlanetData:
	var p := PlanetData.new(4471, 6)
	p.mix = {"water_fraction": water}
	p.generate()
	return p


func _water(p: PlanetData) -> int:
	var n := 0
	for i: int in p.cell_count():
		if p.state[i] == WATER:
			n += 1
	return n


func test_the_saved_mask_and_counts_win_over_a_changed_generator() -> void:
	var old := _survey(0.25)
	for i: int in range(0, old.cell_count(), 7):  # some progress on the old ground
		old.mark_clean(i)
	var saved := old.to_dict()
	var land_then := old.land_count()
	var done_then := old.restored_count()
	var now := _survey(0.28)  # the "new version": more sea
	var flipped := 0
	for i: int in now.cell_count():
		if (now.state[i] == WATER) != (old.state[i] == WATER):
			flipped += 1
	gut.p("O014: water 0.25 -> 0.28 moves %d of %d cells between land and water" % [flipped, now.cell_count()])
	assert_gt(flipped, 0, "the changed generator really moves the coast")
	assert_true(now.apply_dict(saved), "an older save still loads on the changed generator")
	assert_eq(now.land_count(), land_then, "land is the saved land")
	assert_eq(now.restored_count(), done_then, "the cleaned count is the saved count")
	assert_almost_eq(now.restored_fraction(), old.restored_fraction(), 1e-9)
	assert_eq(_water(now), _water(old), "no new water swallowed saved junk")


func test_a_lower_recount_never_takes_back_progress_or_a_planet() -> void:
	var k := Homeward.current_planet()
	Homeward.store_current(0.40)
	var kept := Homeward.stored_pct(k)
	var seen1 := Homeward.discovered(1)
	Homeward.store_current(0.05)  # the same planet recounted on a changed mask
	assert_almost_eq(Homeward.stored_pct(k), kept, 1e-9, "stored progress never lowers")
	assert_eq(Homeward.discovered(1), seen1, "the next planet stays discovered")
