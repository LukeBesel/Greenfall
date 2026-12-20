extends RefCounted
## O057 call meter for a DISPOSABLE instrumented copy (instrument.py adds one line at the top of
## each metered function there). Never referenced by production code on any branch.

static var calls: Dictionary = {}  # name -> int
static var callers: Dictionary = {}  # "name <- file:line func" -> int
static var on: bool = true


static func hit(name: String) -> void:
	if not on:
		return
	calls[name] = int(calls.get(name, 0)) + 1
	var st: Array = get_stack()
	if st.size() >= 3:
		var parts: Array[String] = []
		for i: int in range(2, mini(st.size(), 5)):
			parts.append("%s:%d %s" % [str(st[i]["source"]).get_file(), int(st[i]["line"]), str(st[i]["function"])])
		var k := "%s <- %s" % [name, " <- ".join(parts)]
		callers[k] = int(callers.get(k, 0)) + 1


static func reset() -> void:
	calls.clear()
	callers.clear()
