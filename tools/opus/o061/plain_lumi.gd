extends AutoplayBot
## O061: the production pacing bot (tools/autoplay.gd) as Lumi's input, with every purchase
## removed: it cleans, presses, carries and sells bales, and never shops, researches or flies.
## The O061 driver makes the only purchases (the card's chain).

var drop_for_haulers := true  # false: Lumi carries every bale to the scale herself


func _manage(_p: Patch) -> void:
	_log_card()


func _shop(_want: Dictionary) -> void:
	pass


func _campaign(_p: Patch) -> void:
	pass


func _haulers() -> int:
	return super._haulers() if drop_for_haulers else 0


func write_report() -> void:
	pass  # never overwrite screenshots/autoplay_report.json
