class_name MadeSounds
extends RefCounted
## The synthesised sounds, made ahead: every one is pure maths with a fixed seed, so each start made the
## very same ones again (1.3 s before the title and 1 s behind the loading screen, up to ten on a slow
## laptop). tools/first_start/sounds.gd writes them to audio/made/. Run it after a change to a synth;
## tests/test_made_sounds.gd compares. Without a file the sound is made as before.
## Names no autoload: Audio.make_early() asks here before any exists.

const DIR: String = "res://audio/made/%s.res"
const GROUPS: Array[String] = ["start", "animals", "native", "crickets"]

static var off: bool = false  # the writer and the tests want the maths


## What `group`'s maker returns, or {}. A dictionary of the caller's own; the streams are shared.
static func group(id: String) -> Dictionary:
	var path: String = DIR % id
	if off or not ResourceLoader.exists(path):
		return {}
	return (load(path).get_meta("made") as Dictionary).duplicate(true)


## The same from the synths, for the file.
static func make(id: String) -> Dictionary:
	var was: bool = off
	off = true
	var out: Dictionary = {}
	match id:
		"start":
			var audio: GDScript = load("res://autoload/Audio.gd")
			out = audio.call("_make_start")
		"animals": FaunaSounds._synth_all(out)
		"native": FaunaNativeSounds.synth_all(out)
		"crickets": out["loop"] = FaunaSounds.make_crickets()
	off = was
	return out


static func write(id: String) -> int:
	var r := Resource.new()
	r.set_meta("made", make(id))
	return ResourceSaver.save(r, DIR % id, ResourceSaver.FLAG_COMPRESS)
