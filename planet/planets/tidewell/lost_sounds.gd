extends RefCounted
## The lost ferry's sounds by name: the recorded one (`tw_lost_<name>`, data/sound_files.json) once it
## is there, until then a sound of the game's that comes close.

const PRE: String = "tw_lost_"


static func play(sound: String, instead: String, pitch: float, volume_db: float) -> void:
	if Audio.has_sound(PRE + sound):
		Audio.play(PRE + sound, 1.0, volume_db)
	else:
		Audio.play(instead, pitch, volume_db)


## Only recorded ones loop; level 0 ends it.
static func loop(sound: String, level: float) -> void:
	if Audio.has_sound(PRE + sound):
		Audio.loop(PRE + sound, level)
