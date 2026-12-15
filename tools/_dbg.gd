extends SceneTree
func _init() -> void:
	await process_frame
	var A = root.get_node("Audio")
	var S = root.get_node("Settings")
	S.sound_captions = true
	print("gap ", SoundCfg.min_gap("detector", ""), " chance ", SoundCfg.chance("detector",""), " db ", SoundCfg.sound_db("detector",""), " once ", SoundCfg.once_until("detector",""), " film ", A.film_quiet_now())
	A.play("detector", 1.0, -80.0)
	print("said ", SoundCaptions.said)
	SoundCaptions.heard("detector")
	print("said2 ", SoundCaptions.said)
	quit()
