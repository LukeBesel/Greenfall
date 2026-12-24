# Puzzle help

Settings > Puzzles (`Settings.puzzle_help`): NORMAL is the game as it is, EASIER is more forgiving, SKIP is easier
and adds "Finish this for me" to Juno's bar. The code asks `systems/puzzle_help.gd`, never the setting itself.

**Easier.** `PuzzleHelp.wider(x)` makes a time window or a distance 1.75 times as large, and leaves it alone on NORMAL.
In use: the perfect bale, the beetles' toss and warning, the time a world event lasts, the gold ring on the next spot
of an `in_order` job.

**Skip.** The node that runs a step has `can_skip_step(def) -> bool` and `skip_step(def) -> void` (and, if it likes,
`skip_text(def) -> String`). `skip_step` ends the step the way playing it does: same counts, same save, same things
standing there. It never writes `objective_step`; the card sees the count and moves on. It does nothing the second time.

| Puzzle | Offered |
|---|---|
| A base's own job (`island_jobs.gd`, `foundry_jobs.gd`) | at that base |
| Lamp roads, a drive with OH-3, a leg of the mail round | from anywhere on the planet |
| The restart checklist | always |

Not offered, because it is one press or costs money: Sam's switch, starting the boat, OH-3's call and loading, the
garden, the bridge, building a base. Not offered yet, though they are real puzzles: the base jobs with a play of their own
(`valve_play.gd`, `crane_play.gd`, `tern_walk.gd`) and the chapters below. Trash over a skipped spot stays and pays as ever.

## To add on other branches

None of this is run. `island_jobs.gd`, `mail_run.gd` and `ochre_lamp_line.gd` have changed on both sides: expect a merge.

**Tidewell, `island_jobs.gd`** (jobs with a play). First in `can_skip_step`, then after the guard in `skip_step`:
```gdscript
	if is_instance_valid(_play):
		return is_instance_valid(_purpose) and _site == _purpose.site and _is_due() and bool(_play.call("can_skip"))
```
```gdscript
	if is_instance_valid(_play):
		_play.call("skip")
		return
```
`outer_play.gd`: `func can_skip() -> bool: return false` and `func skip() -> void: pass`.

**`valve_play.gd`**. Easier: `_wrong >= (1 if PuzzleHelp.easier() else WRONG_SHOWS)` in `_turn`.
```gdscript
func can_skip() -> bool:
	return _board != null and _line() < count()

func skip() -> void:
	state()["read"] = true
	for line: int in range(_line(), count()):
		var k: int = _valve_of(line)
		jobs.call("count_done", k)
		_dress(k)
	Audio.play("clank", 1.0, -4.0)
```

**`crane_play.gd`**. Easier: `PuzzleHelp.wider(GRAB_M)` in `_under`, `PuzzleHelp.wider(SET_M)` in `_words` and `_use`.
```gdscript
func can_skip() -> bool:
	return _crane != null and not _busy and _next() >= 0

func skip() -> void:
	if _held >= 0:
		_hook.get_node("Load").queue_free()
		_held = -1
	for k: int in PIECES:
		if not done(k):
			_lying[k].visible = false
			_tower[k].visible = true
			jobs.call("count_done", k)
	_set_light()
	Audio.play("ding", 0.8, -3.0)
	_leave()
```

**`tern_walk.gd`**. Easier: `PuzzleHelp.wider(LOST_M)` in both places in `_process`.
```gdscript
func can_skip() -> bool:
	return _nest != null and _next() >= 0

func skip() -> void:
	if _led >= 0:
		_come_home()
	for k: int in count():
		if not done(k):
			jobs.call("count_done", k)
			_dress(k)
	_dress_nest()
```

**`grove_run.gd`** (one islet at a time; the tray and the hat are one press each). In `mail_run.gd`, first in
`can_skip_step`: `if _part(def) != null: return bool(_part(def).call("can_skip", def))`, and after the guard in `skip_step`:
`if _part(def) != null: _part(def).call("skip")`, with what stands there now under `else:`.
```gdscript
func can_skip(def: Dictionary) -> bool:
	return ready_ and loaded() and islet_now() < count() and str(def.get("key")) == key_of(islet_now())

func skip() -> void:
	var i: int = islet_now()
	var find: int = _spots(i).size() - 1
	var had_find: bool = _done(i, find)
	for k: int in _spots(i).size():
		if _done(i, k):
			continue
		var id: String = "%d:%d" % [i, k]
		(_state["done"] as Array).append(id)
		if _things.has(id):
			_drop(id)  # _tend puts it back as it looks when done
	_count(i)
	if not had_find:
		_found(i)
	_grow_up(i)
```

**Rime, `tales/tales.gd`**:
```gdscript
func can_skip_step(def: Dictionary) -> bool:
	var tale: Node3D = _of(def)
	return tale != null and bool(tale.call("can_skip", def))

func skip_step(def: Dictionary) -> void:
	if can_skip_step(def):
		_of(def).call("skip", def)
```
`tales/tale.gd`, under "For the chapter". A chapter overrides `_solve`: it sets `state` to the solved one, dresses what
stands (`standing(name)`), and may count more. A chapter without a `_solve` is still counted, but its ice looks unsolved.
```gdscript
func can_skip(def: Dictionary) -> bool:
	return world != null and not _asleep and not def.is_empty() and step() == def and counted(str(def["key"])) < int(def.get("target", 1))

func skip(def: Dictionary) -> void:
	_solve(def)
	count(str(def["key"]), int(def.get("target", 1)))

func _solve(_def: Dictionary) -> void:
	pass
```

**Ochre, `moments/ochre_moments.gd`** (near the moment only). In `ochre_lamp_line.gd`, in the `match` of `can_skip_step`:
`"moment": return moments != null and moments.can_skip_step(def)`, and after the guard in `skip_step`:
`if str(def.get("trail")) == "moment": moments.skip_step(def)` and a bare `return`.
```gdscript
func can_skip_step(def: Dictionary) -> bool:
	var m: OchreMoment = of(def)
	return m != null and m.built and not m.is_done()

func skip_step(def: Dictionary) -> void:
	if can_skip_step(def):
		var m: OchreMoment = of(def)
		m.finish_all()  # each moment sets its own state here, not only the count
		m.clear()
		m.build()
		Audio.play("fanfare", 1.0, -8.0)
```
