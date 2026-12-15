extends SceneTree
## [F147] godot --headless --path . -s tools/fable/f147/run_probe.gd -- [--f147-seeds=4471,146] [--f147-stride=N] [--f147-field] [--f147-fix] [--f147-west]
## East bank edge starts with the bridge open: the ramp line-up, the deck, the run-out, the lane
## entry and the lane, at walking speed and at full boost, with 0 and 0.25 s of reaction time.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var Fixture: GDScript = load("res://systems/fable/f146/journey_fixture.gd")
	var Probe: GDScript = load("res://systems/fable/f147/speed_probe.gd")
	var seeds := PackedInt32Array([4471])
	var stride := 1
	var field := false
	var fix := false
	var bank := "east"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f147-seeds="):
			seeds = PackedInt32Array()
			for s: String in a.get_slice("=", 1).split(","):
				seeds.append(int(s))
		elif a.begins_with("--f147-stride="):
			stride = int(a.get_slice("=", 1))
		elif a == "--f147-fix":
			fix = true
		elif a == "--f147-west":
			bank = "west"
		elif a == "--f147-field":
			field = true
	for s: int in seeds:
		var fx: RefCounted = Fixture.new()
		fx.build(root, s)
		print("[f147] seed %d lane %s" % [s, fx.has_lane])
		if fx.has_lane:
			fx.open_bridge(true)
			print("[f147] bridge length %.1f m, width %.1f m; %s bank edge starts" % [fx.town.bridge.length, fx.town.bridge.width, bank])
			Probe.report(fx, Probe.run(fx, stride, field, bank))
			if fix:
				print("[f147] with the moving line-up:")
				Probe.report(fx, Probe.run(fx, stride, field, bank, true))
		fx.restore()
	quit(0)
