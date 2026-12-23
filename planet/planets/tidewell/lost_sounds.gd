extends RefCounted
## The lost ferry's sounds by name: the recorded one (`tw_lost_<name>`, data/sounds/tw_lost.json) once it
## is there, until then a sound of the game's that comes close.

const PRE: String = "tw_lost_"


## volume_db is for the stand-in: a recorded one has its level in its file. `soften`: dB off either.
static func play(sound: String, instead: String, pitch: float, volume_db: float, soften: float = 0.0) -> void:
	if Audio.has_sound(PRE + sound):
		Audio.play(PRE + sound, 1.0, -soften)
	else:
		Audio.play(instead, pitch, volume_db - soften)


## Only recorded ones loop; level 0 ends it.
static func loop(sound: String, level: float) -> void:
	if Audio.has_sound(PRE + sound):
		Audio.loop(PRE + sound, level)
