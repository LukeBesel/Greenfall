extends RefCounted
## [F228] Seeded song discovery through the game's own calls, with the language changing between
## steps. The same seed must leave the same saved state whatever language each step ran in.
##
## Steps: the first CD, a CD picked up from the rubble (CdFinds.take), a CD from a treasure
## (Tunes.grant), a scratched disc kept (Tunes.hold) and played (Tunes.spend_scratched), a
## secret CD earned by its flag (Tunes.collect_secret_cds), an old save adopted, a save and load
## as text. Two fixture songs with the SAME title ("Twin Song") are in the library for the run.

const Audit := preload("res://systems/fable/f228/ownership_audit.gd")
const TWINS: Array[String] = ["f228_twin_a", "f228_twin_b"]
const TWIN_TITLE := "Twin Song"

var _keep: Dictionary = {}
var _added: Array = []
var _deck: Node
var toasts: Array[String] = []
var locales_used: Dictionary = {}


func begin() -> void:
	_keep = {"flags": GameState.flags, "stats": GameState.stats, "locale": TranslationServer.get_locale()}
	Tunes.cfg()
	var artist: String = str(Tunes.song("sunbaked").get("artist", ""))
	for id: String in TWINS:
		var e := {"id": id, "title": TWIN_TITLE, "artist": artist, "group": "verdance", "kind": "playlist", "unlock": "cd", "found_on": "verdance"}
		Tunes.songs().append(e)
		Tunes._index[id] = e
		Tunes.file_override[id] = true
		_added.append(e)
	# The live deck is set aside: finding the first CD asks it to play, and a play it starts is
	# booked in the save, which depends on what the deck was doing and not on the discoveries.
	_deck = Audio.get_node_or_null("TunesDirector")
	if _deck:
		_deck.name = "TunesDirectorAsideF228"
	EventBus.toast.connect(_on_toast)


func end() -> void:
	EventBus.toast.disconnect(_on_toast)
	if _deck:
		_deck.name = "TunesDirector"
		_deck = null
	for e: Dictionary in _added:
		Tunes.songs().erase(e)
		Tunes._index.erase(str(e["id"]))
		Tunes.file_override.erase(str(e["id"]))
	_added.clear()
	TranslationServer.set_locale(_keep["locale"])
	GameState.flags = _keep["flags"]
	GameState.stats = _keep["stats"]


func _on_toast(text: String, _kind: Variant = null) -> void:
	toasts.append(text)


static func candidates() -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in Tunes.songs():
		var id: String = str(s["id"])
		if not s.has("secret") and str(s.get("unlock", "cd")) == "cd" and Tunes.has_file(id):
			out.append(id)
	return out


## Plays `steps` seeded steps on a clean save. `language` returns the locale for step i.
## Returns the saved state as canonical text.
func play(seed_n: int, steps: int, language: Callable) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = 228000 + seed_n
	GameState.flags = {}
	GameState.stats = {}
	toasts.clear()
	var pool: Array[String] = candidates()
	var secrets: Array = Tunes.songs().filter(func(s: Dictionary) -> bool: return s.has("secret"))
	for i: int in steps:
		var locale: String = language.call(i)
		TranslationServer.set_locale(locale)
		locales_used[locale] = true
		var id: String = pool[rng.randi() % pool.size()]
		match rng.randi() % 9 if i > 0 else 0:
			0:
				Tunes.find_first_cd()
			1, 2:
				CdFinds.pending()[id] = {"hub": 0, "hex": 100 + i, "planet": "verdance"}
				CdFinds.take(id)
			3:
				Tunes.grant(id)
			4:
				if Tunes.first_cd_found() and not Tunes.is_found(id):
					CdFinds.pending()["s:" + id] = {"hub": 0, "hex": 200 + i, "planet": "verdance", "scratched": true}
					Tunes.hold(id)
			5:
				var case: Array = Tunes.held()
				if not case.is_empty():
					Tunes.spend_scratched(str(case[rng.randi() % case.size()]), false)
			6:
				if not secrets.is_empty():
					GameState.flags[str(secrets[rng.randi() % secrets.size()]["secret"])] = true
					Tunes.collect_secret_cds()
			7:
				Tunes.adopt_old_save()
			8:
				GameState.flags = str_to_var(var_to_str(GameState.flags))
				GameState.stats = str_to_var(var_to_str(GameState.stats))
	return canonical({"flags": GameState.flags, "stats": GameState.stats})


static func canonical(v: Variant) -> String:
	return JSON.stringify(v, "", true)
