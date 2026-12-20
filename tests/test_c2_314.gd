extends GutTest
## [C314] Listener counts across repeated title (main menu) returns, forced state: the title scene is
## instanced and freed like a Quit-to-title / Continue pair. Every Settings signal connection is
## counted, duplicates (same callable twice) separately. docs/claude2/C311.md section C314.

const CEN := preload("res://systems/claude2/c311/census.gd")
const MENU := "res://scenes/main_menu.tscn"


func _settings_conns() -> int:
	return Settings.changed.get_connections().size() + Settings.input_device_changed.get_connections().size()


func _dups(sig: Signal) -> int:
	var seen: Dictionary = {}
	var d := 0
	for c: Dictionary in sig.get_connections():
		var cb: Callable = c["callable"]
		var key := str(cb)  # lambdas print with their own address
		if cb.is_custom():
			key = "%s#%d" % [str(cb), cb.hash()]
		if seen.has(key):
			d += 1
		seen[key] = true
	return d


func test_title_returns_add_no_duplicate_settings_listeners() -> void:
	var c0 := _settings_conns()
	var per: Array = []
	for i: int in 3:
		var m: Node = (load(MENU) as PackedScene).instantiate()
		add_child(m)
		for k: int in 5:
			await get_tree().process_frame
		per.append(_settings_conns() - c0)
		m.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	gut.p("C314: Settings connections above baseline after each title: %s" % str(per))
	assert_eq(_dups(Settings.changed), 0, "no callable connected twice to Settings.changed")
	assert_eq(_dups(Settings.input_device_changed), 0, "no callable connected twice to input_device_changed")
	var left := _settings_conns() - c0
	gut.p("C314: left after 3 titles freed: %d (pruned on the next Settings signal)" % left)
	Settings.changed.emit()
	await get_tree().process_frame
	assert_lte(_settings_conns() - c0, 0, "the next settings change drops every freed title's bindings")
