class_name RocketTiers
extends RefCounted
## Mk I is built on the pad at Garden Row. Workbench upgrades extend the
## number of bases that the ship can supply. The old cell clock uses play
## time only and remains available for legacy launch data.

static var _data: Dictionary = {}
## Tests pin the clock with this (like Research.now_override); < 0 means the play clock.
static var now_override: float = -1.0


static func _clock() -> float:
	return now_override if now_override >= 0.0 else float(GameState.stats.get("time_played", 0.0))


static func data() -> Dictionary:
	if _data.is_empty():
		_data = Economy.read_json("res://data/rockets.json")
	return _data


static func tier() -> int:
	if DevHooks.has("rocket-tier"):
		return clampi(int(DevHooks.get_f("rocket-tier", 1.0)), 1, max_tier())
	return clampi(int(GameState.flags.get("rocket_tier", 1)), 1, max_tier())


static func max_tier() -> int:
	return maxi(1, (data().get("tiers", []) as Array).size())


static func def(t: int = -1) -> Dictionary:
	var want: int = tier() if t < 0 else t
	for d: Dictionary in data().get("tiers", []):
		if int(d["tier"]) == want:
			return d
	return {}


## [v6pace] Hubs of a round planet this rocket can keep restored, the start hub included.
static func hub_limit(t: int = -1) -> int:
	return int(def(t).get("hubs", 99))


static func next_def() -> Dictionary:
	return def(tier() + 1) if tier() < max_tier() else {}


## The Windpump gives Lumi the coil. Keep the Mk I budget safe until the
## hull exists. An inbound rocket is already built before prepare_arrival
## transfers its ownership to the destination.
static func can_refit() -> bool:
	return not ShuttleBuild.building and (Hub.rocket_built() or GameState.flags.get("arrived_from_rocket", false) or DevHooks.has("rocket"))


## "" if the next tier can be bought now, else the reason it can't.
static func blocker() -> String:
	var lock: String = lock_reason()
	if lock != "":
		return lock
	var price: Dictionary = next_def().get("cost", {})
	if not Hub.can_pay(price):
		var need := Currencies.need_text(price, true)
		if not need.is_empty():
			return need
		return TranslationServer.translate("Not enough %s or Parts") % Currencies.local_unit()  # [money] [planets-money]
	return ""


## What stands in the way of the next tier besides its price ("" = only the price is left).
static func lock_reason() -> String:
	var nd: Dictionary = next_def()
	if nd.is_empty():
		return TranslationServer.translate("Top tier")
	if not can_refit():
		return TranslationServer.translate("Build the rocket")
	var rq: String = str(nd.get("requires_research", ""))
	if rq != "" and not Research.has(rq):
		return TranslationServer.translate("Needs the Rocket Cargo research")
	return ""


static func upgrade() -> bool:
	if blocker() != "":
		return false
	var nd: Dictionary = next_def()
	if not Hub.pay(nd.get("cost", {})):
		return false
	GameState.flags["rocket_tier"] = int(nd["tier"])
	GameState.stats["rocket_tier"] = int(nd["tier"])  # [v6pace] the card's "Upgrade the rocket" steps read it
	# A new rocket comes with full cells.
	GameState.flags.erase("rocket_ready_at")
	EventBus.toast.emit(TranslationServer.translate("Rocket upgraded: %s.") % TranslationServer.translate(str(nd["name"])), "story")
	return true


## Seconds until the energy cells are full again (0 = ready).
static func recharge_left() -> float:
	if DevHooks.has("auto-launch"):
		return 0.0
	var at: float = float(GameState.flags.get("rocket_ready_at", 0.0))
	# [beat] Never more than a full recharge (clock set back, or a save from another clock): restart
	# the countdown from now instead of waiting for the old timestamp.
	var full: float = float(def().get("recharge_s", 0.0))
	if at - _clock() > full:
		at = _clock() + full
		GameState.flags["rocket_ready_at"] = at
	return maxf(0.0, at - _clock())


static func mark_launched() -> void:
	var r: float = float(def().get("recharge_s", 0.0))
	if r > 0.0:
		GameState.flags["rocket_ready_at"] = _clock() + r
	else:
		GameState.flags.erase("rocket_ready_at")


static func fmt_time(s: float) -> String:
	var n: int = int(ceil(s))
	@warning_ignore("integer_division")
	return "%d:%02d" % [n / 60, n % 60]
