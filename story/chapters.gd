class_name Chapters
extends RefCounted
## [chapters] The journey in chapters (data/chapters.json, keyed by planet id), so the player always
## knows which part of it they are in. A chapter starts at a story step (data/objectives.json id)
## or a goal (data/goals.json id) and lasts until the next one starts. The card's timeline is the
## story chain first, then the goal chain in file order: a step or goal belongs to the last chapter
## whose start comes at or before it, so a goal off the main path (one left over from earlier)
## belongs to the chapter the card is already in. A planet with no entry has no chapters (-1).
## Static: Objectives asks for the chapter of its step, ObjectiveCard shows its label.

const PATH: String = "res://data/chapters.json"

static var _cfg: Dictionary = {}
static var _story: Array = []
static var _goals: Array = []


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


## The planet's chapters in order ([] when it has none). "" = the planet the card is for.
static func list(planet: String = "") -> Array:
	var p: String = planet if planet != "" else PlanetSteps.planet()
	var v: Variant = cfg().get(p, [])
	if not (v is Array):
		return []
	# [flow] Chapters marked "flow" belong to one way through Verdance's start: "walk" (a save on the
	# old walk to Garden Row) or "bellford" (the river city, the bridge and the crash).
	var walk: bool = Objectives.walk_flow()
	var out: Array = []
	for ch: Variant in v:
		var fl: String = str((ch as Dictionary).get("flow", "")) if ch is Dictionary else ""
		if (fl == "walk" and not walk) or (fl == "bellford" and walk):
			continue
		out.append(ch)
	return out


## The story steps' ids in data/objectives.json order (the default timeline).
static func story_ids() -> Array:
	if _story.is_empty():
		for d: Variant in Economy.read_json("res://data/objectives.json").get("objectives", []):
			_story.append(str((d as Dictionary).get("id", "")))
	return _story


## The goals' ids in data/goals.json order.
static func goal_ids() -> Array:
	if _goals.is_empty():
		for d: Variant in Economy.read_json("res://data/goals.json").get("goals", []):
			_goals.append(str((d as Dictionary).get("id", "")))
	return _goals


## Where a chapter starts on the timeline: its story step's place in `steps`, else the number of
## steps plus its goal's place in data/goals.json; -1 when its start is on neither list.
static func start_pos(ch: Dictionary, steps: Array = []) -> int:
	var ids: Array = steps if not steps.is_empty() else story_ids()
	var at: String = str(ch.get("starts_at", ""))
	var s: int = ids.find(at)
	if s >= 0:
		return s
	var g: int = goal_ids().find(at)
	return ids.size() + g if g >= 0 else -1


## The chapter at a place on the timeline: the one with the latest start at or before `pos`.
static func at_pos(pos: int, steps: Array = [], planet: String = "") -> int:
	var l: Array = list(planet)
	var best: int = -1
	var best_at: int = -1
	for i: int in l.size():
		var sp: int = start_pos(l[i], steps)
		if sp >= 0 and sp <= pos and sp >= best_at:
			best = i
			best_at = sp
	return best


## The chapter of story step `step` (its index in `steps`, the card's chain as ids; default
## data/objectives.json).
static func of_step(step: int, steps: Array = [], planet: String = "") -> int:
	return at_pos(step, steps, planet)


## The chapter of a goal on the card after the story. "" = every goal done (the last chapter); a
## goal not in data/goals.json counts as the last story step.
static func of_goal(goal_id: String, steps: Array = [], planet: String = "") -> int:
	var n: int = (steps if not steps.is_empty() else story_ids()).size()
	var gi: int = goal_ids().size() if goal_id == "" else goal_ids().find(goal_id)
	return at_pos(n + gi if gi >= 0 else n - 1, steps, planet)


## The chapter whose id this is (-1: none).
static func index_of(id: String, planet: String = "") -> int:
	var l: Array = list(planet)
	for i: int in l.size():
		if str((l[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


## The furthest chapter among these ids (flags.chapters_seen), -1 when none is on this planet.
static func highest(ids: Array, planet: String = "") -> int:
	var best: int = -1
	for id: Variant in ids:
		best = maxi(best, index_of(str(id), planet))
	return best


static func entry(i: int, planet: String = "") -> Dictionary:
	var l: Array = list(planet)
	return l[i] if i >= 0 and i < l.size() else {}


## The chapter's number as the player reads it (1, 2, ...).
static func number(i: int) -> int:
	return i + 1


static func title(i: int, planet: String = "") -> String:
	var t: String = str(entry(i, planet).get("title", ""))
	return TranslationServer.translate(t) if t != "" else ""


## The card's small label: "Chapter 3 · The first crew" ("" without a chapter).
static func label(i: int, planet: String = "") -> String:
	var t: String = title(i, planet)
	if t == "":
		return ""
	return TranslationServer.translate("Chapter %d · %s") % [number(i), t]


## WREN's line as the chapter starts (English; the caller translates).
static func line(i: int, planet: String = "") -> String:
	return str(entry(i, planet).get("line", ""))


## What the chapter gave, said as it ends (translated; "" when none).
static func done_text(i: int, planet: String = "") -> String:
	var t: String = str(entry(i, planet).get("done", ""))
	return TranslationServer.translate(t) if t != "" else ""


## A notice with a chapter's done line after it, as one more sentence ("。" in Chinese and Japanese).
static func with_done(notice: String, done: String) -> String:
	if done == "":
		return notice
	var cjk: bool = Subtitles.max_chars_for(notice + done) == Subtitles.MAX_CHARS_CJK
	return notice + ("。" if cjk else ". ") + done
