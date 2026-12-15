extends GutTest
## [claude Q14] Worn looks across profiles and travel (issue #98 Q14; docs/qa/claude/q14.md).
## Lumi's worn design and Builder look (flags.patch_skin, flags.lumi_style, flags.lumi_looks), the
## rocket's livery (flags.ship_style: worn and bought) and Glim's look (flags.glim) live in each
## world's own save. On the old snapshot c11b84d9 a new planet carried only data/cradle.json
## carry_flags, so whatever was worn was lost (the travel tests failed there). The profile locker
## (systems/locker_items.gd, archived by CradleMode.bank and restored by restore_locker) now carries
## them; these tests guard that, and that nothing leaks into a new profile.

var _keep: Array
var _profile: Dictionary
var _dir: String
var _slot: int


func before_each() -> void:
	_keep = [GameState.currencies.duplicate(), GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world,
		GameState.districts, GameState.current_hub]
	_profile = CradleMode.profile.duplicate(true)
	_dir = SaveManager.dev_dir
	_slot = SaveManager.slot
	SaveManager.dev_dir = "claude_q14_test"
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0


func after_each() -> void:
	for s: int in 12:
		SaveManager.delete_save(s)
	SaveManager.dev_dir = _dir
	SaveManager.slot = _slot
	CradleMode.profile = _profile
	GameState.currencies = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.world = _keep[3]
	GameState.districts = _keep[4]
	GameState.current_hub = _keep[5]
	GameState.reload_in_memory = false


## A non-default design worn, a Builder look, a bought and worn ship paint, a Glim shell.
func _dress() -> Dictionary:
	var design: String = ""
	for id: String in Designs.ids():
		if id != Designs.DEFAULT:
			design = id
			break
	GameState.flags["skins_unlocked"] = [Designs.DEFAULT, design]
	assert_true(Designs.select(design), "design %s worn" % design)
	var look: Dictionary = LumiStyle.preset(design)
	LumiStyle.set_current(look)
	var ship: Dictionary = ShipStyle.st()
	ship["owned"] = ["paints:midnight"]
	ship["paint"] = "midnight"
	var g: Dictionary = Glim.st()
	g["shells"] = "test_shell"
	return {"design": design, "lumi_style": JSON.stringify(GameState.flags["lumi_style"]), "paint": "midnight"}


func _save_here() -> void:
	SaveManager.slot = 0
	SaveManager.enabled = true
	assert_true(SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict()), "Verdance saved in slot 0")


func test_worn_design_and_look_come_along_to_a_new_planet() -> void:
	var worn: Dictionary = _dress()
	_save_here()
	CradleMode.launch_new_world()
	assert_eq(CradleMode.current_index(), 1, "on the new world")
	assert_eq(Designs.current(), str(worn["design"]), "Lumi still wears %s on the new planet" % worn["design"])
	assert_eq(JSON.stringify(GameState.flags.get("lumi_style", {})), str(worn["lumi_style"]), "and the Builder look he saved")


func test_bought_and_worn_ship_paint_comes_along_to_a_new_planet() -> void:
	_dress()
	_save_here()
	CradleMode.launch_new_world()
	assert_true(ShipStyle.unlocked("paints", "midnight"), "a paint bought with cubes stays bought on the next planet")
	assert_eq(ShipStyle.worn("paints"), "midnight", "and the rocket still wears it")


func test_back_home_the_old_planet_keeps_its_look() -> void:
	var worn: Dictionary = _dress()
	_save_here()
	CradleMode.launch_new_world()
	assert_true(CradleMode.switch_world(0))
	assert_eq(Designs.current(), str(worn["design"]), "back on Verdance its save's look is there")
	assert_eq(ShipStyle.worn("paints"), "midnight")


func test_a_new_profile_starts_undressed() -> void:
	_dress()
	_save_here()
	GameState.new_game()  # what a new or empty profile starts from
	assert_eq(Designs.current(), Designs.DEFAULT, "nothing worn leaks into a new profile")
	assert_false(GameState.flags.has("lumi_style"), "no Builder look")
	assert_eq(ShipStyle.worn("paints"), str(ShipStyle.items("paints")[0]["id"]), "the default rocket paint")
	assert_false(ShipStyle.unlocked("paints", "midnight"), "nothing bought")


func test_switching_back_to_a_profile_restores_its_look() -> void:
	var worn: Dictionary = _dress()
	_save_here()
	var d: Dictionary = GameState.to_dict()
	GameState.new_game()
	GameState.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_eq(Designs.current(), str(worn["design"]), "the profile's own save brings its look back")
	assert_eq(ShipStyle.worn("paints"), "midnight")
