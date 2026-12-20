extends GutTest
## O058: subscriptions left behind by screens that come and go.
## The full title <-> game loop runs in tools/opus/o058/cycle_probe.gd (real game, minutes);
## this suite pins the one bounded leftover it found (Settings.bind_text) and the census tool.

const Census := preload("res://tools/opus/o058/census.gd")


func _stale_binds() -> int:
	var n := 0
	for cbs: Array in Settings._text_binds:
		if not cbs.is_empty():
			n += 1
	return n


func test_freed_bound_label_stays_subscribed_until_the_next_settings_change() -> void:
	Settings.changed.emit()  # prune whatever earlier suites left
	var base_binds := _stale_binds()
	var base_conns := Settings.changed.get_connections().size()
	var base_dev := Settings.input_device_changed.get_connections().size()
	for i: int in 5:
		var l := Label.new()
		add_child(l)
		Settings.bind_text(l, func() -> String: return "x")
		l.free()
	# Five freed labels: both signals still hold their two lambdas each, and the list keeps them.
	assert_eq(Settings.changed.get_connections().size(), base_conns + 5)
	assert_eq(Settings.input_device_changed.get_connections().size(), base_dev + 5)
	assert_eq(_stale_binds(), base_binds + 5)
	# A new bind_text does not prune them (its filter only drops entries already cleared).
	var keep := Label.new()
	add_child_autofree(keep)
	Settings.bind_text(keep, func() -> String: return "kept")
	assert_eq(_stale_binds(), base_binds + 6, "stale entries survive another bind")
	# The next change runs each apply once, which sees the freed label and disconnects.
	Settings.changed.emit()
	assert_eq(Settings.changed.get_connections().size(), base_conns + 1)
	assert_eq(keep.text, "kept")
	Settings.bind_text(keep, func() -> String: return "kept2")  # filter now drops the cleared arrays
	assert_eq(_stale_binds(), base_binds + 2)


func test_census_counts_connections_and_freed_targets() -> void:
	var src := Node.new()
	add_child_autofree(src)
	src.add_user_signal("ping")
	var a := Node.new()
	var b := Node.new()
	add_child_autofree(a)
	add_child(b)
	src.connect("ping", a.queue_free)
	src.connect("ping", b.queue_free)
	var c := Census.connections(src)
	assert_eq(int(c["total"]), 2)
	assert_eq(int(c["freed"]), 0)
	b.free()  # Node.free disconnects its incoming connections: nothing may be left behind
	c = Census.connections(src)
	assert_eq(int(c["total"]), 1)
	assert_eq(int(c["freed"]), 0)
