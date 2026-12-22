extends GutTest
## Panels that hid or smeared their own text: key brackets, name tiles, hidden pages, the shard paper.


func test_a_key_in_parentheses_reads_once() -> void:
	assert_eq(HUD._bare_keys("See them in the Codex ({open_codex})."), "See them in the Codex {open_codex}.")
	assert_eq(HUD._bare_keys("図鑑（{open_codex}）で見られます。"), "図鑑{open_codex}で見られます。")
	assert_eq(HUD._bare_keys("Rest (a while)"), "Rest (a while)")


func test_name_tiles_fit_the_longest_name() -> void:
	var flow := HFlowContainer.new()
	flow.size = Vector2(700, 100)
	add_child_autofree(flow)
	for t: String in ["Rat", "Employee of the Month"]:
		var b := Button.new()
		b.text = t
		b.clip_text = true
		flow.add_child(b)
	CodexScreen._fit_tiles(flow, 60.0)
	for b: Button in flow.get_children():
		assert_false(b.clip_text)
		assert_gte(b.custom_minimum_size.x, b.get_minimum_size().x)


func test_pages_nothing_unlocks_are_left_out_until_a_save_holds_one() -> void:
	var before: Variant = GameState.flags.get("codex", [])
	GameState.flags["codex"] = []
	var ids := func() -> Array: return CodexScreen._listed_categories().map(func(c: Dictionary) -> String: return str(c["id"]))
	assert_false("frontiers" in ids.call())
	assert_eq(CodexScreen._entry_counts().y, Codex.total() - Codex.total("frontiers"))
	GameState.flags["codex"] = ["frontiers:dust_flats"]
	assert_true("frontiers" in ids.call())
	GameState.flags["codex"] = before
