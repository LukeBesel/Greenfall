extends GutTest
## Scratch probe (not a regression): prints one interruption pair in detail.
const Chain := preload("res://tools/claude2/c201/chain.gd")
var c: Chain
func before_each() -> void:
	c = Chain.new()
	c.begin()
func after_each() -> void:
	c.end()
func _dump(tag: String) -> void:
	gut.p("%s: planet %d slot %d cur %d parts %.0f live %s visible %s audit %s" % [tag, Homeward.current_planet(), SaveManager.slot, CradleMode.current_index(), c.parts(), str(c._live()), str(c.visible()), str(c.audit())])
	gut.p("%s: files %s" % [tag, Chain.describe(c.files())])
	gut.p("%s: worlds %s receipt %s" % [tag, str(CradleMode.worlds()), str(CradleMode.CampaignParts.receipt(CradleMode.profile))])
func test_dbg() -> void:
	if not Chain.native():
		pending("no shim")
		return
	c.earn(37.0)
	assert_true(c.save())
	var acked0 := c.acked.duplicate(true)
	var rec1 := c.record(c.fly.bind(1, true))
	for s1: Dictionary in rec1["states"]:
		if s1["label"] != "before #8 rename profile.save.tmp":
			continue
		gut.p("S1 " + Chain.describe(s1["files"]))
		c.crash_to(s1["files"], acked0)
		gut.p("continue %s" % c.continue_game())
		_dump("after continue")
		c.spend(30.0)
		gut.p("ledger %s" % str(c.ledger))
		var acked1 := c.acked.duplicate(true)
		var rec2 := c.record(c.save)
		for s2: Dictionary in rec2["states"]:
			if s2["label"] != "before #4 rename slot_0.save.tmp":
				continue
			gut.p("S2 " + Chain.describe(s2["files"]))
			for how: String in ["continue", "pick 0", "pick 1"]:
				c.crash_to(s2["files"], acked1)
				var ok: bool = c.continue_game() if how == "continue" else c.pick(int(how.get_slice(" ", 1)))
				gut.p("%s -> %s" % [how, ok])
				_dump(how)
				if how == "pick 1":
					gut.p("fly 0 -> %s" % c.fly(0))
					_dump("pick 1 > fly 0")
					gut.p("fly 1 -> %s" % c.fly(1))
					_dump("pick 1 > fly 0 > fly 1")
	pass_test("probe")
