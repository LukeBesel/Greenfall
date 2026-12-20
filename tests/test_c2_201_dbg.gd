extends GutTest
const Chain := preload("res://tools/claude2/c201/chain.gd")
var c: Chain
func before_each() -> void:
	c = Chain.new()
	c.begin()
func after_each() -> void:
	c.end()
func test_dbg() -> void:
	c.earn(37.0)
	assert_true(c.save())
	var acked0 := c.acked.duplicate(true)
	var rec1 := c.record(c.fly.bind(1, true))
	for s1: Dictionary in rec1["states"]:
		if not (s1["label"] as String).contains("#9 close-write slot_1.save.tmp torn(half)"):
			continue
		gut.p("state " + s1["label"] + " :: " + Chain.describe(s1["files"]))
		c.crash_to(s1["files"], acked0)
		gut.p("continue %s planet %d parts %.0f files %s" % [c.continue_game(), Homeward.current_planet(), c.parts(), Chain.describe(c.files())])
		gut.p("audit " + str(c.audit()))
		gut.p("world1 rec " + str(CradleMode.worlds()[1]))
		gut.p("receipt " + str(CradleMode.CampaignParts.receipt(CradleMode.profile)))
		gut.p("pre slot %d cur %d" % [SaveManager.slot, CradleMode.current_index()])
		gut.p("padsave %s files %s slot %d" % [c.save(), Chain.describe(c.files()), SaveManager.slot])
		gut.p("travel %s parts %.0f flags_acl %s files %s slot %d cur %d orbit %s" % [Homeward.travel_to_planet(1, null), c.parts(), str(GameState.flags.get("arrival_crew_levels")), Chain.describe(c.files()), SaveManager.slot, CradleMode.current_index(), str(GameState.orbit)])
