class_name Tunes
extends RefCounted
## [tunes] The song library: the owner's songs (audio/songs/<id>.mp3, listed in data/songs.json)
## and the CDs that unlock them. Pure rules are static (tests, the save round trip); playback is
## audio/tunes_director.gd, a child of the Audio autoload, reached through the helpers below.
##
## - A song whose file is missing is skipped everywhere, so new MP3s can be dropped in by id.
## - Songs with unlock "start" are owned at once. CDs come from rubble, treasure or a curiosity.
##   Owned CDs live in GameState.flags.songs.found, in discovery order.
## - The first CD starts the owned-song shuffle. Its song travels with Lumi. Other CDs
##   play on the yard's CD player, or anywhere after Glim's Music upgrade.

const PATH: String = "res://data/songs.json"
const DIR: String = "res://audio/songs/"
const SHUFFLE: String = "shuffle"
const OFF: String = "off"  # [v10snd] the radio's Stop: no song until the player picks again
const NIGHT_MOODS: Array[String] = ["night"]
const RESTORED_AT: float = 0.55  # fallback for cfg "restored_at"
## [v6sound] Drop-in songs: any of these in audio/songs/ or one folder below it (a planet id, or
## any other name for "everywhere"). A file with no entry in data/songs.json gets default_entry().
const EXTS: Array[String] = ["mp3", "ogg", "wav"]
## When a song may play (entry "moments"). docs/ADJUSTING.md, "Music and sound".
const MOMENTS: Array[String] = ["title", "intro", "explore", "night", "restored", "base_restored", "launch", "ending"]

static var _cfg: Dictionary = {}
static var _files: Dictionary = {}  # [v6sound] id -> res:// path of its audio file (scan_files)
static var _index: Dictionary = {}  # id -> entry
static var _broken: Dictionary = {}  # id -> true: the file is there but will not load (logged once)
static var _scanned: bool = false
static var _streams: Dictionary = {}  # id -> AudioStream
static var _glim: GDScript
static var _glim_checked: bool = false
## Tests: pretend these ids have (true) or lack (false) a file, whatever is on disk.
static var file_override: Dictionary = {}
static var _title_opened: bool = false  # [v1menu] the title has played its first song this launch


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
		_scan()
	return _cfg


## Every song: the entries of data/songs.json, then the files that were dropped in with no entry.
static func songs() -> Array:
	return cfg().get("songs", [])


static func song(id: String) -> Dictionary:
	cfg()
	return _index.get(id, {})


## The main theme's id (cfg "main_theme"): first at launch, the most common, never twice in a row.
static func main_id() -> String:
	return str(cfg().get("main_theme", "greenfall_main"))


# --- Drop-in files [v6sound] ---------------------------------------------------------------

## "My New Song.mp3" -> "my_new_song".
static func slug(file_name: String) -> String:
	var out: String = ""
	for ch: String in file_name.get_basename().to_lower():
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.trim_prefix("_").trim_suffix("_")


## The audio files under `dir`: {id: {path, folder, name}}. One folder deep. In an exported game
## only the ".import" stubs are listed, so those count too.
static func scan_files(dir: String = DIR) -> Dictionary:
	var out: Dictionary = {}
	var folders: Array[String] = [""]
	for sub: String in DirAccess.get_directories_at(dir):
		folders.append(sub)
	for folder: String in folders:
		var base: String = dir.path_join(folder) if folder != "" else dir
		var names: Array = Array(DirAccess.get_files_at(base))
		names.sort()
		for f: String in names:
			var n: String = f.trim_suffix(".import").trim_suffix(".remap")
			if not EXTS.has(n.get_extension().to_lower()):
				continue
			var id: String = slug(n)
			if id == "" or out.has(id):
				continue
			out[id] = {"path": base.path_join(n), "folder": folder, "name": n.get_basename()}
	return out


## The entry a file gets when data/songs.json does not list it: title from the file name, owned
## from the start, in the background shuffle on its folder's planet (any other folder: everywhere).
static func default_entry(id: String, file_name: String, folder: String, planet_ids: Array) -> Dictionary:
	var t: String = file_name.replace("_", " ").strip_edges()
	if t == t.to_lower():
		t = t.capitalize()
	var d: Dictionary = cfg_defaults().duplicate(true)
	d.merge({"id": id, "title": t, "auto": true, "planets": [folder] if planet_ids.has(folder) else ["all"]}, true)
	return d


## cfg "defaults": what a dropped-in file with no entry gets.
static func cfg_defaults() -> Dictionary:
	var d: Dictionary = {"artist": "", "group": "story", "kind": "playlist", "unlock": "start", "bpm": 100,
		"weight": 1.0, "volume_db": 0.0, "moments": ["title", "explore", "night"], "desc": ""}
	var v: Variant = _cfg.get("defaults")
	if v is Dictionary:
		d.merge(v as Dictionary, true)
	return d


static func planet_ids() -> Array:
	var ids: Array = []
	var v: Variant = _cfg.get("planets")
	if v is Dictionary:
		ids = (v as Dictionary).keys().filter(func(k: Variant) -> bool: return not str(k).begins_with("_"))
	if ids.is_empty():
		ids = ["verdance", "ochre", "tidewell", "rime", "anvil"]
	return ids


static func _scan() -> void:
	_index.clear()
	_files.clear()
	var list: Array = _cfg.get("songs", [])
	if not _cfg.has("songs"):
		_cfg["songs"] = list
	var found_files: Dictionary = scan_files()
	var by_file: Dictionary = {}  # an entry may name its file: "file": "ochre/My Song.mp3"
	for s: Dictionary in list:
		_index[str(s["id"])] = s
		if s.has("file"):
			by_file[slug(str(s["file"]).get_file())] = str(s["id"])
	var ids: Array = planet_ids()
	var added: Array[String] = []
	for fid: String in found_files:
		var f: Dictionary = found_files[fid]
		var id: String = str(by_file.get(fid, fid))
		if not _index.has(id):
			var e: Dictionary = default_entry(id, str(f["name"]), str(f["folder"]), ids)
			list.append(e)
			_index[id] = e
			added.append(id)
		_files[id] = str(f["path"])
	if _scanned:
		return
	_scanned = true
	var missing: int = 0
	for id: String in _index:
		if not _files.has(id):
			missing += 1
	print("[tunes] %d songs listed, %d with a file, %d waiting for one (skipped)%s" % [_index.size() - added.size(),
		_files.size() - added.size(), missing, ("; picked up with defaults: " + ", ".join(added)) if not added.is_empty() else ""])


## Reads data/songs.json and the folder again (tests, or after files changed).
static func reload() -> void:
	_cfg = {}
	_streams.clear()
	_broken.clear()
	cfg()


## Where a song may play: [] = by its group (the old rule), else planet ids or "all".
static func planets_of(id: String) -> Array:
	var v: Variant = song(id).get("planets")
	if v is String:
		return [str(v)]
	return v if v is Array else []


## When a song may play (MOMENTS). Entries without "moments" get them from their kind.
static func moments(id: String) -> Array:
	var s: Dictionary = song(id)
	var v: Variant = s.get("moments")
	if v is String:
		return [str(v)]
	if v is Array:
		return v
	if s.is_empty():
		return []
	if not bool(s.get("shuffle", true)):
		return ["title"]
	match str(s.get("kind", "playlist")):
		"night":
			return ["title", "night"]
		"restored":
			return ["title", "restored"]
	return ["title", "explore", "night"]


static func has_moment(id: String, moment: String) -> bool:
	return moments(id).has(moment)


## True when the song may play on `planet` at all.
static func on_planet(id: String, planet: String) -> bool:
	var ps: Array = planets_of(id)
	if not ps.is_empty():
		return ps.has("all") or ps.has(planet)
	if planet_list(planet).has(id):
		return true
	var s: Dictionary = song(id)
	return str(s.get("kind", "playlist")) not in ["night", "restored"] or str(s.get("group", "")) == planet


## cfg "planets".<planet>: that planet's own playlist and rule overrides ({} if none).
static func planet_cfg(planet: String) -> Dictionary:
	var v: Variant = cfg().get("planets")
	if v is Dictionary and (v as Dictionary).get(planet) is Dictionary:
		return (v as Dictionary)[planet]
	return {}


## Songs a planet lists by hand (cfg planets.<planet>.songs): they play there at full weight.
static func planet_list(planet: String) -> Array:
	var v: Variant = planet_cfg(planet).get("songs")
	return v if v is Array else []


## A music rule (gap_s, main_share, ...): the planet's override if it has one, else the global one.
static func rule(key: String, planet: String, fallback: Variant) -> Variant:
	var pc: Dictionary = planet_cfg(planet)
	if pc.has(key):
		return pc[key]
	return cfg().get(key, fallback)


## Volume trim of a song in dB (entry "volume_db").
static func trim_db(id: String) -> float:
	return clampf(float(song(id).get("volume_db", 0.0)), -40.0, 12.0)


## Songs (files present) for a story moment on `planet`: "intro", "launch", "ending",
## "base_restored". These play whether or not the CD is owned.
static func moment_songs(moment: String, planet: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in available():
		if is_secret(id) and not is_found(id):
			continue
		if has_moment(id, moment) and (on_planet(id, planet) or planets_of(id).is_empty()):
			out.append(id)
	return out


static func artists() -> Array:
	return cfg().get("artists", [])


static func artist(id: String) -> Dictionary:
	for a: Dictionary in artists():
		if str(a["id"]) == id:
			return a
	return {}


## Display title / artist name of a song (English; tr() where shown).
static func title(id: String) -> String:
	return str(song(id).get("title", id))


static func artist_name(id: String) -> String:
	return str(artist(str(song(id).get("artist", ""))).get("name", ""))


static func bpm_of(id: String) -> float:
	return float(song(id).get("bpm", 100.0))


## The song's audio file ("" until one is dropped in).
static func path(id: String) -> String:
	cfg()
	return str(_files.get(id, ""))


## True when the song's file is in the build (imported) or on disk, and loads.
static func has_file(id: String) -> bool:
	if _broken.has(id):
		return false
	if file_override.has(id):
		return bool(file_override[id])
	cfg()
	return _files.has(id)


## Loads the song (imported resource, else the raw file). null when missing or unreadable: the
## song is then skipped everywhere from now on and the reason is logged once.
static func stream(id: String) -> AudioStream:
	if _streams.has(id):
		return _streams[id]
	var s: AudioStream = null
	var p: String = path(id)
	if p != "":
		if ResourceLoader.exists(p):
			s = load(p) as AudioStream
		elif FileAccess.file_exists(p) and _file_size(p) > 256:  # an empty file is not a song
			match p.get_extension().to_lower():
				"mp3": s = AudioStreamMP3.load_from_file(p)
				"ogg": s = AudioStreamOggVorbis.load_from_file(p)
				"wav": s = AudioStreamWAV.load_from_file(p)
	if s != null and s.get_length() <= 0.05:
		s = null  # empty or damaged
	if s == null:
		mark_broken(id, "no file" if p == "" else "will not load: " + p)
	elif s.get("loop") != null:
		s.set("loop", false)  # the director loops and crossfades by hand
	_streams[id] = s
	return s


static func _file_size(p: String) -> int:
	var f := FileAccess.open(p, FileAccess.READ)
	return int(f.get_length()) if f else 0


## Skips a song everywhere from now on (logged once).
static func mark_broken(id: String, why: String) -> void:
	if not _broken.has(id):
		_broken[id] = true
		print("[tunes] skipping %s (%s)" % [id, why])


static func clear_cache() -> void:
	_streams.clear()
	_broken.clear()
	_glim = null
	_glim_checked = false


## Song ids whose files exist (data order).
static func available() -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in songs():
		if has_file(str(s["id"])):
			out.append(str(s["id"]))
	return out


# --- Owned CDs ---------------------------------------------------------------------------

static func st() -> Dictionary:
	var v: Variant = GameState.flags.get("songs")
	if not (v is Dictionary):
		v = {}
		GameState.flags["songs"] = v
	var d: Dictionary = v
	if not (d.get("found") is Array):
		d["found"] = []
	return d


static func is_start(id: String) -> bool:
	return str(song(id).get("unlock", "cd")) == "start"


## A curiosity's saved flag is its receipt, even if the player discovers
## the secret before the first CD, or the audio is missing from this build.
static func is_secret(id: String) -> bool:
	return song(id).has("secret")


## Cradle Mode brings the music discovery along without completing the
## underlying local curiosity in another world.
static func secret_earned(id: String) -> bool:
	var flag := str(song(id).get("secret", ""))
	if flag.is_empty():
		return false
	var receipts: Variant = st().get("secrets")
	return bool(GameState.flags.get(flag, false)) or (receipts is Array and flag in receipts)


static func secret_source(id: String) -> String:
	match str(song(id).get("secret", "")):
		"jukebox_encore":
			return TranslationServer.translate("The Last Jukebox")
		"egg_lost_cat":
			return TranslationServer.translate("Lost: Biscuit")
		"race_oc_chase":
			return TranslationServer.translate("Sandstorm Run")
		"race_tw_grand":
			return TranslationServer.translate("Grand Regatta")
	return ""


static func secret_hint(id: String) -> String:
	if not is_secret(id) or is_found(id):
		return ""
	var flag := str(song(id)["secret"])
	if secret_earned(id):
		return TranslationServer.translate("To get this CD, first find %s by the landing pad.") % TranslationServer.translate(title(first_cd_id())) if not first_cd_found() else ""
	match flag:
		"jukebox_encore":
			if bool(GameState.flags.get("egg_jukebox", false)):
				return TranslationServer.translate("Thump the jukebox again.")
			return TranslationServer.translate("Wake the jukebox in Old Town.")
		"egg_lost_cat":
			var posters := EggCollect.count("lost_cat")
			if posters >= 3:
				return TranslationServer.translate("Find Biscuit and pet him.")
			return TranslationServer.translate("Read the lost cat posters in Old Town (%d/3).") % posters
		"race_oc_chase":
			return TranslationServer.translate("Win the race Sandstorm Run on Ochre.")
		"race_tw_grand":
			return TranslationServer.translate("Win the race Grand Regatta on Tidewell.")
	return ""


## Reconcile earned bonus CDs on pickup and Continue. The first song keeps
## playing and the radio stays on the player's chosen mode.
static func collect_secret_cds(quiet: bool = false) -> void:
	if not first_cd_found():
		return
	for entry: Dictionary in songs():
		if not entry.has("secret"):
			continue
		var id := str(entry["id"])
		if not secret_earned(id) or not has_file(id) or not grant(id, true):
			continue
		if not quiet:
			EventBus.toast.emit(discovery_text(id), "story")


static func is_found(id: String) -> bool:
	if song(id).is_empty():
		return false
	return is_start(id) or id in (st()["found"] as Array)


## Owned songs that can play (start songs plus found CDs, files present), data order.
static func found() -> Array[String]:
	var out: Array[String] = []
	for id: String in available():
		if is_found(id):
			out.append(id)
	return out


static func found_count() -> int:
	return found().size()


## Adds a CD to the collection (true if new). Announces it unless quiet.
static func grant(id: String, quiet: bool = false) -> bool:
	if song(id).is_empty() or is_found(id):
		return false
	if is_secret(id) and (not first_cd_found() or not secret_earned(id) or not has_file(id)):
		return false
	(st()["found"] as Array).append(id)
	_drop_owned_previews()
	GameState.inc_stat("cds_found")
	print("[tunes] CD found: %s" % id)
	if not quiet:
		EventBus.toast.emit(discovery_text(id), "story")
		Audio.play("find_rare", 1.0, -6.0)  # [finds] a CD found in the rubble (CdFinds.take); the first CD is quiet here
	return true


static func discovery_text(id: String) -> String:
	var key := Settings.glyph("open_juno")
	var hint := TranslationServer.translate("Press %s at the CD player. Juno’s Music upgrade lets you play anywhere.") % key
	if glim_music():
		hint = TranslationServer.translate("Press %s to play it anywhere.") % key
	return toast_text(id) + ". " + hint


static func toast_text(id: String) -> String:
	if OnePlanet.planet_closed(home(id)):  # [one planet] no word of a planet nobody can visit
		return TranslationServer.translate("New CD: %s by %s") % [TranslationServer.translate(title(id)), TranslationServer.translate(artist_name(id))]
	return TranslationServer.translate("New CD: %s by %s, from %s") % [TranslationServer.translate(title(id)),
		TranslationServer.translate(artist_name(id)), planet_name(home(id))]


# --- One planet in this release (systems/one_planet.gd) -------------------------------------

## "by Two Suns Tango Orchestra, from Verdance" (translated). An artist from a planet this release
## has not opened is credited by name alone.
static func credit(id: String) -> String:
	var who: String = TranslationServer.translate(artist_name(id))
	if OnePlanet.planet_closed(home(id)):
		return TranslationServer.translate("by %s") % who
	return TranslationServer.translate("by %s, from %s") % [who, planet_name(home(id))]


## The planet whose rubble holds the CD, for the lists. The first CD counts as found where it lies
## (data/songs.json first_cd.planet: by the start pad), whichever planet its band comes from.
static func where_found(id: String) -> String:
	if id == first_cd_id():
		return str(first_cd_cfg().get("planet", found_on(id)))
	return found_on(id)


## A CD the lists leave out: it lies on a planet this release has not opened and Lumi does not
## own it. An owned one (the first CD, an old save's) stays.
static func cd_hidden(id: String) -> bool:
	return OnePlanet.on() and not is_found(id) and OnePlanet.planet_closed(where_found(id))


## The CDs the player is shown (data order): available() without the hidden ones.
static func listed() -> Array[String]:
	var out: Array[String] = []
	for id: String in available():
		if not cd_hidden(id):
			out.append(id)
	return out


## The artists the Codex lists: all of them, or while planets are closed the ones with a CD
## that can be shown.
static func listed_artists() -> Array:
	if not OnePlanet.on():
		return artists()
	return artists().filter(func(a: Dictionary) -> bool: return not listed_songs_by(str(a["id"])).is_empty())


static func listed_songs_by(artist_id: String) -> Array[String]:
	var out: Array[String] = []
	for id: String in songs_by(artist_id):
		if not cd_hidden(id):
			out.append(id)
	return out


## The planet the song's artist lived on: its intact CD is found there.
static func home(id: String) -> String:
	var a: Dictionary = artist(str(song(id).get("artist", "")))
	return str(a.get("home", song(id).get("found_on", "")))


static func artist_home(artist_id: String) -> String:
	return str(artist(artist_id).get("home", ""))


# --- Scratched CDs: one play, then they break -------------------------------------------

static func scratch_cfg() -> Dictionary:
	return cfg().get("scratched", {})


## Scratched CDs in the CD case (song ids, may repeat).
static func held() -> Array:
	var st_: Dictionary = st()
	if not (st_.get("scratched") is Array):
		st_["scratched"] = []
	return st_["scratched"]


## A permanent unlock (including another planet's library) frees up its old case slots. So does a song that became
## a prize since: an older save's scratched copy of it could never be played and kept its slot for good.
static func _drop_owned_previews() -> void:
	var case: Array = held()
	for i: int in range(case.size() - 1, -1, -1):
		if is_found(str(case[i])) or is_secret(str(case[i])):
			case.remove_at(i)


static func case_size() -> int:
	return int(scratch_cfg().get("case_size", 4))


static func case_full() -> bool:
	return held().size() >= case_size()


## Keeps a scratched CD for later (false when the case is full or the song is owned already).
static func hold(id: String) -> bool:
	if case_full() or is_found(id) or is_secret(id) or song(id).is_empty():
		return false
	held().append(id)
	CdFinds.pending().erase("s:" + id)
	return true


## Songs a scratched CD may carry on `planet`: ones you don't own yet (files present), not
## already in your case. A scratched CD previews another planet.
static func scratch_candidates(planet: String) -> Array[String]:
	var other: Array[String] = []
	for id: String in available():
		if id == first_cd_id() or is_secret(id) or is_found(id) or id in held() or cd_hidden(id):
			continue
		if home(id) != planet:
			other.append(id)
	return other


static func plays() -> Dictionary:
	var st_: Dictionary = st()
	if not (st_.get("plays") is Dictionary):
		st_["plays"] = {}
	return st_["plays"]


static func note_play(id: String) -> void:
	plays()[id] = int(plays().get(id, 0)) + 1


static func play_count(id: String) -> int:
	return int(plays().get(id, 0))


## Muting either slider must not silently spend the only listen.
static func scratch_muted() -> bool:
	return not Audio.music_enabled or Settings.master_volume <= 0.0001 or Settings.songs_volume <= 0.0001 \
		or no_sound_device(AudioServer.get_driver_name(), DisplayServer.get_name())


## The engine's Dummy driver "plays" without a sound: a listen would be spent unheard. Headless runs
## (tests) always use it and are exempt.
static func no_sound_device(driver: String, display: String) -> bool:
	return driver == "Dummy" and display != "headless"


## A full case can play a disc straight from its saved spot in the rubble.
## Leave it there until it actually starts, just as a kept CD waits in the case.
static func can_play_scratched(id: String, in_rubble: bool = false) -> bool:
	if not first_cd_found() or is_secret(id) or is_found(id) or not has_file(id):
		return false
	if in_rubble:
		var spot: Variant = CdFinds.pending().get("s:" + id)
		return spot is Dictionary and bool(spot.get("scratched", false))
	return id in held()


static func play_scratched(id: String, in_rubble: bool = false) -> bool:
	var d: Node = director()
	return d != null and bool(d.call("play_once", id, in_rubble))


## Spend exactly one physical copy before any start signal can trigger a save.
## The end-of-song effect never modifies the save that happens to be open then.
static func spend_scratched(id: String, in_rubble: bool) -> bool:
	if not can_play_scratched(id, in_rubble):
		return false
	if in_rubble:
		CdFinds.pending().erase("s:" + id)
	else:
		held().erase(id)
	note_play(id)
	GameState.inc_stat("scratched_cds_played")
	return true


## CDs still in the ground (rubble and treasures), in data order.
static func cds_left(planet: String) -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in songs():
		var id: String = str(s["id"])
		if not s.has("secret") and str(s.get("unlock", "cd")) == "cd" and str(s.get("found_on", "")) == planet and has_file(id) and not is_found(id):
			out.append(id)
	return out


## The planet a CD is found on ("" for start songs).
static func found_on(id: String) -> String:
	return str(song(id).get("found_on", home(id)))


static func planet_name(planet: String) -> String:
	var k: int = Homeward.planet_index(planet)
	return Homeward.planet_name(k) if k >= 0 else TranslationServer.translate(planet.capitalize())


## Artists with at least one owned song (data order). The Codex lists only these.
static func known_artists() -> Array[String]:
	var out: Array[String] = []
	var have: Array[String] = found()
	for a: Dictionary in artists():
		for id: String in have:
			if str(song(id).get("artist", "")) == str(a["id"]):
				out.append(str(a["id"]))
				break
	return out


static func songs_by(artist_id: String) -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in songs():
		if str(s.get("artist", "")) == artist_id and has_file(str(s["id"])):
			out.append(str(s["id"]))
	return out


# --- The first CD and the radio (v10snd) ---------------------------------------------------
## The starting CD lies in the rubble near the pad. It plays once on discovery,
## then joins the owned-song shuffle.
## State: GameState.flags.songs.first_cd (true once found). A save from before this rule that
## has already been played counts as found (adopt_old_save).

static func first_cd_cfg() -> Dictionary:
	var v: Variant = cfg().get("first_cd")
	return v if v is Dictionary else {}


## This save's first CD: the one Lumi found (flags.songs.first_id; none noted: a save from when it
## was "old_song"), else the one waiting for him.
static func first_cd_song() -> String:
	var c: Dictionary = first_cd_cfg()
	if bool(st().get("first_cd", false)):
		return str(st().get("first_id", c.get("old_song", c.get("song", ""))))
	return str(c.get("song", ""))


## The first CD's song ("" when there is none or its file is missing: then nothing is gated).
static func first_cd_id() -> String:
	var id: String = first_cd_song()
	return id if id != "" and has_file(id) else ""


static func first_cd_found() -> bool:
	return first_cd_id() == "" or bool(st().get("first_cd", false))


## Both shuffle modes draw only from the player's playable collection.
static func shuffle_pool() -> Array[String]:
	return found()


## The radio is open: the first CD is found, or any CD ([treasures] one hidden at a base, found
## before the first: its line names the radio key), and there is a song to pick.
static func radio_open() -> bool:
	return DevHooks.has("glim-music") or ((first_cd_found() or not (st()["found"] as Array).is_empty()) and not found().is_empty())


## The CD left in the landing deck's radio ("" when its file is missing). It plays at that radio
## before any CD is found. It is the main theme, which every collection holds from the start.
static func radio_disc() -> String:
	var id: String = str(cfg().get("radio_disc", ""))
	return id if id != "" and has_file(id) else ""


## The radio's own CD can be played now: Lumi stands at the radio, or Juno is close enough to work it.
static func radio_disc_ready() -> bool:
	var d := director()
	var deck: Radio = d.get("radio_source") as Radio if d else null
	return radio_disc() != "" and is_instance_valid(deck) and deck.starter and (deck.in_reach() or (glim_built() and deck.in_earshot()))


## Lumi picks up the first CD: the song joins the collection and plays at once (once, then the
## usual quiet and random songs). The caller shows first_cd_text().
static func find_first_cd() -> bool:
	var id: String = first_cd_id()
	if id == "" or bool(st().get("first_cd", false)):
		return false
	st()["first_cd"] = true
	st()["first_id"] = id
	Once.take("toast_first_cd")
	grant(id, true)
	_first_disc_bonus()
	print("[tunes] first CD found at %.1f min: %s" % [float(GameState.stats.get("time_played", 0.0)) / 60.0, id])
	var d: Node = director()
	if d:
		d.call("play_now", id)
	collect_secret_cds()
	return true


## One disc, two tracks. The extra track joins the shuffle without counting as
## another pickup or interrupting the first song. Apply it to existing collections too.
static func _first_disc_bonus() -> void:
	var bonus := str(first_cd_cfg().get("bonus_track", ""))
	if bonus.is_empty() or not first_cd_found() or is_secret(bonus) or not has_file(bonus):
		return
	if not is_found(bonus):
		(st()["found"] as Array).append(bonus)
		_drop_owned_previews()
	var pending := CdFinds.pending()
	pending.erase(bonus)
	pending.erase("s:" + bonus)


## play_now also accepts queued requests. Only the live discovery track
## earns the playback headline, even if a different disc is on the deck.
static func first_cd_playing(id: String, deck: Node = director()) -> bool:
	return deck != null and deck.moment == "first_cd" and deck.current() == id \
		and not deck.paused and not deck.listening_paused and deck.on_air()


static func receiver_control() -> String:
	return Settings.glyph("open_juno")


static func first_cd_text(id: String, deck: Node = director()) -> String:
	var credits := [TranslationServer.translate(title(id)), TranslationServer.translate(artist_name(id))]
	var heading := TranslationServer.translate("New CD: %s by %s") % credits
	if first_cd_playing(id, deck):
		heading = TranslationServer.translate("New CD found, playing now!") + "\n" + TranslationServer.translate("%s by %s") % credits
	# The first CD can turn up minutes before Juno does: no word of him until he is on Lumi's shoulder.
	var about := TranslationServer.translate("A song from three hundred years ago! Juno can play your CDs.") if Glim.is_found() \
		else TranslationServer.translate("A song from three hundred years ago!")
	return heading + "\n" + about + "\n" + TranslationServer.translate("Replay or switch songs") + ("\n" if Settings.last_input_pad else "  ") + receiver_control()


## A save made before the first-CD rule: one that has been played (a clean hex, or the songs it
## already unlocked) has heard music, so it behaves as if the first CD was found, and keeps the
## songs that used to be owned from the start ("first_cd".old_start). A new game gets the CD.
static func adopt_old_save() -> void:
	var d: Dictionary = st()
	if not d.has("first_cd") and first_cd_id() != "":
		var played: bool = float(GameState.stats.get("hexes_cleaned", 0.0)) >= 1.0 or not (d["found"] as Array).is_empty()
		d["first_cd"] = played
		if played:
			for id: Variant in [first_cd_id()] + (first_cd_cfg().get("old_start", []) as Array):
				if not song(str(id)).is_empty() and not is_found(str(id)):
					(d["found"] as Array).append(str(id))
			print("[tunes] an earlier save: the first CD counts as found")
	_first_disc_bonus()
	_drop_owned_previews()
	collect_secret_cds(true)


# --- Shuffle -----------------------------------------------------------------------------

## Whether an owned song fits the background shuffle right now. [v6sound] By its "planets" and
## "moments" (data/songs.json); entries without them follow their group and kind as before.
static func fits(id: String, planet: String, mood: String, restoration: float) -> bool:
	var s: Dictionary = song(id)
	if s.is_empty() or not on_planet(id, planet):
		return false
	var ms: Array = moments(id)
	if ms.has("night" if mood in NIGHT_MOODS else "explore"):
		return true
	return ms.has("restored") and restoration >= float(rule("restored_at", planet, RESTORED_AT))


## Background weight: songs from this planet first, story-neutral ones now and then, other
## planets' songs rarely. Times the song's own "weight".
static func weight(id: String, planet: String) -> float:
	var s: Dictionary = song(id)
	var own: float = maxf(0.0, float(s.get("weight", 1.0)))
	var group: String = str(s.get("group", ""))
	if group == planet or not planets_of(id).is_empty() or planet_list(planet).has(id):
		return own
	if group == "story":
		return own * float(rule("story_weight", planet, 0.5))
	return own * float(rule("other_planet_weight", planet, 0.12))


## The next background song ("" when nothing fits). Never the last one twice in a row while
## another fits; avoids the last few when it can. [v10snd] Nothing before the first CD.
static func pick_next(planet: String, mood: String, restoration: float, recent: Array, rng: RandomNumberGenerator) -> String:
	var pool: Array[String] = []
	if not first_cd_found():
		return ""
	for id: String in shuffle_pool():
		if fits(id, planet, mood, restoration):
			pool.append(id)
	return pick_main_rule(pool, recent, rng, func(id: String) -> float: return weight(id, planet),
		float(rule("main_share", planet, 0.6)))  # [v1menu]


## [v1menu] The owner's rules for the title and the background shuffle (2026-11-08): the main theme
## is the most common song (picked with probability `share`, cfg main_share, whenever it may play),
## the other songs are mixed in by `w`, and the main theme never plays twice in a row (the intro's
## cinematic song in between does not count). "" when only the main theme fits and it just played.
static func pick_main_rule(pool: Array[String], recent: Array, rng: RandomNumberGenerator, w: Callable, share: float = -1.0) -> String:
	var main: String = main_id()
	if share < 0.0:
		share = float(cfg().get("main_share", 0.6))
	var last: String = last_heard(recent)
	var others: Array[String] = []
	for id: String in pool:
		if id != main:
			others.append(id)
	var main_ok: bool = main in pool and last != main
	if main_ok and (others.is_empty() or rng.randf() < share):
		return main
	var id: String = _weighted(others, recent, rng, w)
	return main if main_ok and id == last else id  # the only other song just played: the main theme


## The last song heard before now, skipping cinematic songs (the intro's score).
static func last_heard(recent: Array) -> String:
	for i: int in range(recent.size() - 1, -1, -1):
		if str(song(str(recent[i])).get("kind", "")) != "cinematic" and not has_moment(str(recent[i]), "intro"):
			return str(recent[i])
	return ""


## The CD player's shuffle: every owned song, evenly.
static func pick_any(recent: Array, rng: RandomNumberGenerator) -> String:
	return _weighted(found(), recent, rng, func(_id: String) -> float: return 1.0)


static func _weighted(pool: Array[String], recent: Array, rng: RandomNumberGenerator, w: Callable) -> String:
	if pool.is_empty():
		return ""
	var cand: Array[String] = pool.duplicate()
	# Drop the most recent songs, newest last to go, while at least one is left.
	for i: int in range(recent.size() - 1, -1, -1):
		if cand.size() <= 1:
			break
		var depth: int = recent.size() - 1 - i
		if depth >= maxi(1, int(pool.size() / 2.0)):
			break
		cand.erase(str(recent[i]))
	var total: float = 0.0
	for id: String in cand:
		total += maxf(0.0, float(w.call(id)))
	if total <= 0.0:
		return cand[rng.randi_range(0, cand.size() - 1)]
	var r: float = rng.randf() * total
	for id: String in cand:
		r -= maxf(0.0, float(w.call(id)))
		if r <= 0.0:
			return id
	return cand[cand.size() - 1]


# --- Glim's Music upgrade (wt/buddy; looked up at runtime so either branch runs alone) --

static func glim_music() -> bool:
	if DevHooks.has("glim-music"):
		return true
	if not _glim_checked:
		_glim_checked = true
		for c: Dictionary in ProjectSettings.get_global_class_list():
			if str(c.get("class", "")) == "Glim":
				_glim = load(str(c["path"])) as GDScript
	if _glim == null:
		return false
	return bool(_glim.call("has_music"))


# --- Playback (audio/tunes_director.gd) --------------------------------------------------

static func director() -> Node:
	return Audio.get_node_or_null("TunesDirector")


## A song is really heard. One picked at the CD player goes on without a sound when Lumi is far from it.
static func heard() -> bool:
	var d: Node = director()
	return now_playing() != "" and (str(d.get("context")) != "play" or bool(d.call("on_air")))


## The owned song audible now ("" in a gap, under the synth score, or when nothing plays).
static func now_playing() -> String:
	var d: Node = director()
	return str(d.call("current")) if d else ""


## A skip follows the same collection order as the picker. An uncollected
## track, held preview or out-of-range deck never becomes a shortcut.
static func adjacent(id: String, step: int) -> String:
	if id.is_empty() or step == 0 or not first_cd_found():
		return ""
	var pool := found()
	if first_cd_id() in pool:
		pool.erase(first_cd_id())
		pool.push_front(first_cd_id())
	var i := pool.find(id)
	if i < 0:
		return ""
	for n in range(1, pool.size()):
		var next: String = pool[posmod(i + signi(step) * n, pool.size())]
		if can_play(next):
			return next
	return ""


static func skip_track(step: int) -> bool:
	var deck := director()
	if not deck or not deck.on_air() or deck.scratch_busy():
		return false
	var choice := adjacent(now_playing(), step)
	return not choice.is_empty() and Radio.play(choice)


## Tempo of the song playing now (Glim bobs to it). 100 when none.
static func bpm() -> float:
	var id: String = now_playing()
	return bpm_of(id) if id != "" else 100.0


## [tunes] The title screen's songs: the owned songs of the save shown on the title (start songs
## plus its found CDs), or on a brand-new save just the main theme. [v1menu] The main theme first every time
## the game opens, then pick_main_rule.
static func setup_title(save: Dictionary) -> void:
	var d: Node = director()
	if d == null:
		return
	var pool: Array[String] = []
	var first: String = ""
	var main_w: float = 1.0
	if not save.is_empty():
		var fl: Variant = save.get("flags", {})
		var sv: Variant = (fl as Dictionary).get("songs", {}) if fl is Dictionary else {}
		var got: Variant = (sv as Dictionary).get("found", []) if sv is Dictionary else []
		for id: String in available():
			if is_start(id) or (got is Array and id in (got as Array)):
				pool.append(id)
	elif has_file(main_id()):
		pool.append(main_id())

	if not _title_opened:  # [v1menu] the main theme first whenever the game opens
		_title_opened = true
		first = main_id()
	d.call("set_menu_pool", pool, first, main_w)
	print("[tunes] title pool %s (first %s)" % [",".join(pool), first if first != "" else "-"])
	set_context("menu")


## "menu" (title), "intro" (the opening cinematic), "play" (the background shuffle) or "none".
static func set_context(c: String) -> void:
	var d: Node = director()
	if d:
		d.call("set_context", c)


static func context() -> String:
	var d: Node = director()
	return str(d.get("context")) if d else ""


static func can_play_anywhere(id: String) -> bool:
	if not first_cd_found():
		return false
	if id == SHUFFLE:
		return glim_music() and not found().is_empty()
	return is_found(id) and has_file(id) and (id == first_cd_id() or glim_music())


## Never trust the menu used to reach this list. Check the live yard interaction.
static func can_play(id: String) -> bool:
	if can_play_anywhere(id) or (id == radio_disc() and radio_disc_ready()):
		return true
	if not first_cd_found() or (id != SHUFFLE and (not is_found(id) or not has_file(id))):
		return false
	var d := director()
	var deck: Radio = d.get("radio_source") as Radio if d else null
	return is_instance_valid(deck) and deck.in_reach() and (id != SHUFFLE or not found().is_empty())


static func play(id: String) -> bool:
	if not can_play(id):
		return false
	var d: Node = director()
	if d:
		d.call("set_radio", id)
	return true


## Every owned song back to back, at random.
static func shuffle() -> bool:
	return play(SHUFFLE)


## [v6sound] A story moment ("launch", "ending", "base_restored"): plays one of the songs marked
## for it on this planet, once, over the shuffle. False (and nothing changes) when no song is
## marked for it, so the synth score keeps its part.
static func play_moment(moment: String) -> bool:
	var d: Node = director()
	return d != null and bool(d.call("play_moment", moment))


## [v10snd] Stop: no song at all (the radio's Stop), until a song or "random songs" is picked.
static func off() -> void:
	var d: Node = director()
	if d:
		d.call("set_radio", OFF)


## Glim is built (the radio is shown as Glim's then). Looked up by class name like glim_music().
static func glim_built() -> bool:
	if not _glim_checked:
		_glim_checked = true
		for c: Dictionary in ProjectSettings.get_global_class_list():
			if str(c.get("class", "")) == "Glim":
				_glim = load(str(c["path"])) as GDScript
	return _glim != null and bool(_glim.call("is_found"))


## Back to the background music.
static func stop() -> void:
	var d: Node = director()
	if d:
		d.call("set_radio", "")


## "" (background), "shuffle" or a song id.
static func radio_mode() -> String:
	var d: Node = director()
	return str(d.get("radio")) if d else ""


## The radio (from the first CD on): Shuffle / Pick / Off.
static func open_picker(world: Node) -> void:
	if world == null or not (radio_open() or radio_disc_ready()):
		return
	var p: Node = world.get_node_or_null("TunesPicker")
	if p and p.has_method("open"):
		p.call("open")
