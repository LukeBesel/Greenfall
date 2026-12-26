class_name BaseLines
## Juno's own words at each base (data/planets/<id>/base_lines.json: site -> {bin, clear, wake}), so that
## the tenth base doesn't open with the same three sentences as the second. Without an entry the
## general line stays.

static var _lines: Dictionary = {}  # planet -> its file


static func said(planet: String, site: int, moment: String, otherwise: String) -> String:
	if not _lines.has(planet):
		_lines[planet] = PlanetFiles.read(planet, "base_lines.json")
	var own: Dictionary = (_lines[planet] as Dictionary).get(str(site), {})
	var line: String = str(own.get(moment, ""))
	return otherwise if line == "" else TranslationServer.translate(line)


## Is `line`, as said() gave it, one of this base's own?
static func owns(planet: String, site: int, line: String) -> bool:
	for moment: String in ["bin", "clear", "wake"]:
		if line != "" and said(planet, site, moment, "") == line:
			return true
	return false
