extends GutTest
## Texts put together at the start follow a change of language in the settings.


func after_each() -> void:
	TranslationServer.set_locale("en")


func test_robot_upgrades_follow_the_language() -> void:
	var d: Dictionary = {}
	for x: Dictionary in Economy.upgrade_defs.values():
		if x.has("robot_name") and tr(str(x["part_name"])) != "":
			d = x
			break
	TranslationServer.set_locale("en")
	await wait_physics_frames(1)
	var english: String = d["name"]
	TranslationServer.set_locale("de")
	await wait_physics_frames(1)
	assert_ne(str(d["desc"]), "Every %s you have." % d["robot_name"])
	assert_string_contains(str(d["name"]), tr(str(d["part_name"])))
	TranslationServer.set_locale("en")
	await wait_physics_frames(1)
	assert_eq(str(d["name"]), english)
