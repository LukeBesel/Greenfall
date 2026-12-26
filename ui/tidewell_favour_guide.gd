extends RefCounted
## Tidewell can ask over the radio before Lumi has done anything. "open"
## is only the radio's current island and expires while he is away. Read
## the eight lasting records, including work started without opening a note.
const Notes := preload("res://planet/planets/tidewell/fun_favours_words.gd")
const DATA := "res://planet/planets/tidewell/fun_favours.json"


func append_to(rows: Array[Dictionary], records: Dictionary) -> void:
	var plays: Dictionary = Economy.read_json(DATA).get("plays", {})
	for key: String in plays:
		var saved: Variant = records.get(key)
		if not saved is Dictionary or saved.get("done") == true or saved.get("begun") != true:
			continue
		var action := _action(key, saved)
		if action.is_empty():
			continue
		var site := int(plays[key]["site"])
		var place := HubPlan.hub_name("tidewell", site)
		var title := str(Notes.of(key).get("title", ""))
		if place != "" and title != "":
			rows.append({"site": site, "place": place, "title": title, "action": action})


static func _list(saved: Dictionary, key: String) -> Array:
	return saved[key] if saved.get(key) is Array else []


static func _number(value: Variant) -> float:
	if (value is int or value is float) and is_finite(float(value)):
		return float(value)
	return 0.0


## These tables are arrays of whole numbers. JSON reloads them as floats.
static func _positions(saved: Dictionary, key: String, limit: int) -> Array:
	var result: Array = []
	for n: Variant in _list(saved, key):
		if not (n is int or n is float) or not is_finite(float(n)) or n < 0 or n >= limit or floorf(float(n)) != n:
			return []
		result.append(int(n))
	return result


func _action(key: String, saved: Dictionary) -> String:
	var read: bool = saved.get("read") == true
	match key:
		"bottles":
			# The first layout puts water in the bottles all by itself.
			var water := _positions(saved, "water", 6)
			var tried := _number(saved.get("cranks")) > 0.0 or (water.size() == 5 and water != [4, 3, 5, 0, 1])
			if tried and water != [2, 0, 1, 2, 3]:
				return tr("Adjust a bottle that stays still when the horn sounds.")
			if read or tried:
				return tr("crank the horn")
		"crab":
			var waves := _number(saved.get("waved"))
			if waves >= 2:
				return tr("Lead the crab the rest of the way to the pool.")
			if read or waves > 0 or _number(saved.get("m")) > 0:
				return tr("Stay in front of the crab. Wave back when it stops.")
		"seamark":
			var n := _list(saved, "pile").size()
			if n == 6:
				return tr("Let the tower settle.")
			if n < 6 and (read or n > 0):
				return tr("Balance another piece on the tower · %d/6") % n
		"sign":
			var prints := 0
			for entry: Variant in _list(saved, "fields"):
				if entry is Array and entry.size() == 2:
					prints += 1
			if prints == 3:
				return tr("hang up the sign")
			if prints < 3 and (read or prints > 0):
				return tr("Dip a stencil and stamp an empty space · %d/3") % prints
		"pipe":
			if saved.get("bare") == true:
				return tr("shut the valve")
			if read:
				return tr("Follow the dripping pipes and lift the tub.")
		"lantern":
			var turns := _positions(saved, "turns", 12)
			if turns == [0, 0, 0] or turns == [6, 6, 6]:
				return tr("Choose the card that matches the shadow.")
			if read or (turns.size() == 3 and turns != [5, 8, 3]):
				return tr("Turn the tables until the shadows form a picture.")
		"terns":
			var named := _positions(saved, "named", 3)
			if read or not named.is_empty():
				for k: int in 3:
					if k not in named:
						return [tr("Stand still at the post with one stud."),
							tr("Turn your back to the post with two studs."),
							tr("Take sardines to the post with three studs.")][k]
		"phone":
			var found := _number(saved.get("found"))
			if found == 3:
				return tr("pick up the phone")
			if found >= 0 and found < 3 and (read or found > 0 or not _list(saved, "open").is_empty()):
				return tr("Open a door that shakes when the phone rings · %d/3") % int(found)
	return ""
