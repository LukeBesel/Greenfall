class_name HexSalvage
extends RefCounted
## Salvage from Lumi's first clears. Ordinary crew clears never feed this accumulator.
## Knobs: data/parts.json "hex_salvage" (parts per hex, plus per far base woken).

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var f := FileAccess.open("res://data/parts.json", FileAccess.READ)
		var d: Variant = JSON.parse_string(f.get_as_text()) if f else null
		_cfg = (d as Dictionary).get("hex_salvage", {}) if d is Dictionary else {}
		if _cfg.is_empty():
			_cfg = {"parts": 0.0}
	return _cfg


## Parts one first-time hex clean pays now (a fraction is carried to the next hex).
static func per_hex() -> float:
	var c: Dictionary = cfg()
	var woken: float = float(GameState.stats.get("hubs_woken", 0.0))
	return maxf(0.0, float(c.get("parts", 0.0)) + float(c.get("per_hub", 0.0)) * woken)


## Pays the salvage of one hex cleaned for the first time; returns the whole Parts paid.
static func pay() -> int:
	var acc: float = float(GameState.orbit.get("salvage_acc", 0.0)) + per_hex()
	var whole: int = int(floor(acc))
	GameState.orbit["salvage_acc"] = acc - float(whole)
	if whole > 0:
		GameState.add_currency("parts", BigNum.from_float(float(whole)))
	return whole
