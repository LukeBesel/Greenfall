extends RefCounted
## Give a roll up to two visual outcomes. Dividing a single weight in
## half keeps its interval, even when the field filters by lift first.
## There are no additional random draws or extra pieces in the pile.


static func mix(source: Dictionary, table: Dictionary) -> Dictionary:
	var result := source.duplicate(true)
	for pool: String in ["models", "shore"]:
		var kinds: Dictionary = result.get(pool, {})
		for kind: String in kinds:
			var changed: Array = []
			for row: Dictionary in kinds[kind]:
				var options: Array = table.get(str(row.get("id", "")), [])
				if options.is_empty() or options.size() > 2:
					changed.append(row)
					continue
				for visual: Dictionary in options:
					var item := row.duplicate()
					item["field_model"] = str(visual["field_model"])
					item["field_lie"] = float(visual["field_lie"])
					if options.size() == 2:
						item["w"] = float(row.get("w", 1.0)) * 0.5
					changed.append(item)
			kinds[kind] = changed
	return result
