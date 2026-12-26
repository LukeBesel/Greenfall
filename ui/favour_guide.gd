extends RefCounted
## Juno's reminder for repairs on this planet. Reading does not visit a
## host, make a save record, play a line or claim a reward. A note the player
## opened counts. An invitation that came over the radio on its own doesn't.
const Verdance := preload("res://planet/planets/verdance/favours/rules.gd")
const Rime := preload("res://planet/planets/rime/fun/favour_rules.gd")
const RimeWords := preload("res://planet/planets/rime/fun/favour_words.gd")
const Anvil := preload("res://planet/planets/anvil/fun/favour_rules.gd")
const AnvilWords := preload("res://planet/planets/anvil/fun/favour_words.gd")
const Tidewell := preload("res://ui/tidewell_favour_guide.gd")
const RIME_SITES := "res://planet/planets/rime/fun/favours.json"
# Ochre can arrive on either side of this page.
const OCHRE := "res://planet/planets/ochre/favours/favour_rules.gd"
const OCHRE_WORDS := "res://planet/planets/ochre/favours/favour_words.gd"

var _last: Dictionary = {}
var _rows: Array[Dictionary] = []


static func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


## The Goals page refreshes every 0.4 s while paused. Watch only the local
## favour records. Return the same list until the data or language changes.
func rows(planet: String, flags: Dictionary) -> Array[Dictionary]:
	var records: Dictionary = {}
	match planet:
		"verdance": records = _dict(flags.get(Verdance.FLAG))
		"ochre":
			for i: int in range(2, 8):
				var key := "ochre_favour_%d" % i
				if flags.has(key):
					records[str(i)] = flags[key]
		"tidewell": records = _dict(_dict(_dict(flags.get("tw_fun")).get("favours")).get("favs"))
		"rime": records = _dict(flags.get("rime_fun_favours"))
		"anvil": records = _dict(_dict(flags.get("anvil_fun")).get("favours"))
	var snapshot := {"planet": planet, "lang": TranslationServer.get_locale(), "records": records}
	if _last == snapshot:
		return _rows
	_last = snapshot.duplicate(true)
	_rows = []
	if records.is_empty():
		return _rows
	match planet:
		"verdance": _verdance(flags)
		"ochre": _ochre(records)
		"tidewell":
			var tide := Tidewell.new()
			tide.append_to(_rows, records)
		"rime": _rime(records)
		"anvil": _anvil(records)
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["site"] < b["site"])
	return _rows


func _add(planet: String, site: int, title: String, action: String, stand: int = -1) -> void:
	var place := HubPlan.hub_name(planet, site)
	if place == "" or title == "" or action == "":
		return
	if stand >= 0:
		action = tr("Stand %d  ·  %s") % [stand + 1, action]
	_rows.append({"site": site, "place": place, "title": title, "action": action})


func _verdance(flags: Dictionary) -> void:
	var jobs := _dict(Economy.read_json(Verdance.DATA).get("favours"))
	for hub: Dictionary in HubPlan.entries("verdance"):
		var site := int(hub["site"])
		var job := _dict(jobs.get(str(hub["id"])))
		if job.is_empty():
			continue
		var record := Verdance.record(flags, job)
		var steps: Variant = record.get("steps")
		if not steps is Array or job["steps"][0]["id"] not in steps:
			continue
		var choices := Verdance.choices(job, record)
		if not choices.is_empty():
			_add("verdance", site, tr(str(job["title"])), tr(str(choices[0]["prompt"])))


## A loaded array contains floats. Reject a malformed save before passing
## numbers to a prompt or following a move. No arbitrary index or mesh count.
static func _ints(raw: Variant, length: int) -> Array:
	if not raw is Array or raw.size() != length:
		return []
	var row: Array = []
	for n: Variant in raw:
		if not (n is int or n is float) or not is_finite(float(n)) or n < -1 or n > 47 or floorf(float(n)) != n:
			return []
		row.append(int(n))
	return row


func _rime(records: Dictionary) -> void:
	var sites := _dict(Economy.read_json(RIME_SITES).get("sites"))
	var words := RimeWords.new()
	for key: String in sites:
		var job := _dict(records.get(key))
		var row := _ints(job.get("row"), 3)
		if job.get("done") == true or row.is_empty() or not _rime_row(key, row) or Rime.complete(key, row):
			continue
		var k := _next("rime", 0, key, row)
		if k >= 0:
			_add("rime", int(sites[key]), _rime_title(key), words.action(key, row, k), k)


static func _rime_row(key: String, p: Array) -> bool:
	if key == "crates":
		return p.max() <= 2 and p.count(-1) <= 1
	if p.min() < 0:
		return false
	match key:
		"brood": return p[0] <= 1 and p[2] <= 1 and Rime.count(p) in [1, 2]
		"lamps": return p.max() <= 1
		"beans": return Rime.count(p) == 6
		"supper":
			var packed := Rime.count(p)
			if packed > Rime.ORDER.size():
				return false
			var portions := [0, 0, 0]
			for i: int in packed:
				portions[Rime.ORDER[i]] += 1
			return portions == p
		"vanes": return p.max() <= 3
	return false


func _rime_title(key: String) -> String:
	match key:
		"brood": return tr("Two ducklings")
		"lamps": return tr("The ferry lamps")
		"beans": return tr("Six pots of beans")
		"crates": return tr("Flour under a leaky roof")
		"supper": return tr("The night shift’s supper")
		"vanes": return tr("Three weather vanes")
	return ""


func _anvil(records: Dictionary) -> void:
	for site: int in Anvil.SITES:
		var job := _dict(records.get(str(site)))
		if job.get("begun") != true or job.get("done") == true:
			continue
		var row := Anvil.read(site, job)
		if Anvil.solved(site, row):
			continue
		var k := _next("anvil", site, "", row)
		if k >= 0:
			_add("anvil", site, _anvil_title(site), AnvilWords.prompt(site, row, k, true))


func _anvil_title(site: int) -> String:
	match site:
		Anvil.QUARRY: return tr("Nine paving stones")
		Anvil.CUT: return tr("The keeper’s barges")
		Anvil.SMELT: return tr("A vine cutting")
		Anvil.STACK: return tr("The supper bell")
		Anvil.RAIN: return tr("Water for the kettle")
		Anvil.FLUES: return tr("The two flues")
	return ""


func _ochre(records: Dictionary) -> void:
	if not ResourceLoader.exists(OCHRE) or not ResourceLoader.exists(OCHRE_WORDS):
		return
	var rules := load(OCHRE) as GDScript
	var labels := load(OCHRE_WORDS) as GDScript
	if rules == null or labels == null:
		return
	var words: RefCounted = labels.new()
	for key: String in records:
		var site := int(key)
		var saved: Variant = records[key]
		if not saved is Array or saved.is_empty() or saved.size() > 11:
			continue
		var row: Array = rules.call("read", site, saved)
		if row != _ints(saved, saved.size()) or bool(rules.call("done", site, row)):
			continue
		var k := _next("ochre", site, "", row, rules)
		if k >= 0:
			_add("ochre", site, words.call("title", site), words.call("action", site, row, k), k)


## Show just the first action on a shortest route from the saved position.
## An arbitrary legal move can send a player in circles. Use the real rules
## on copies only. At most 455 positions in these jobs. Ropes are below.
static func _next(planet: String, site: int, key: String, start: Array, rules: GDScript = null) -> int:
	if planet == "ochre" and site == 7:
		var peg := _lash(rules, start)
		return peg if peg >= 0 else int(start.back())  # undo a blocked end
	var queue: Array[Array] = [start]
	var first: Array[int] = [-1]
	var seen := {}
	seen[str(start)] = true
	var head := 0
	while head < queue.size() and head < 512:
		var row := queue[head]
		for k: int in (4 if planet == "ochre" else 3):
			var after: Array
			var done := false
			match planet:
				"rime":
					after = row.duplicate()
					if not Rime.move(key, after, k):
						continue
					done = Rime.complete(key, after)
				"anvil":
					after = Anvil.advance(site, row, k)
					done = Anvil.solved(site, after)
				"ochre":
					after = rules.call("move", site, row, k)
					done = bool(rules.call("done", site, after))
				_: return -1
			var choice := k if head == 0 else first[head]
			if done:
				return choice
			var code := str(after)
			if not seen.has(code):
				seen[code] = true
				queue.append(after)
				first.append(choice)
		head += 1
	return -1


## At most ten ties. Try to extend this rope before suggesting an undo.
## A peg that traps the rope can never be the next recommendation.
static func _lash(rules: GDScript, row: Array) -> int:
	for k: int in 5:
		var longer: Array = rules.call("move", 7, row, k)
		if longer.size() <= row.size():
			continue
		if bool(rules.call("done", 7, longer)) or _lash(rules, longer) >= 0:
			return k
	return -1
