extends Node
## Says Tidewell's own story lines at their moments, each once (data/planets/tidewell/story.json):
## "letter" when Pim's Hill is awake, "three_quarters" at 75% clean, and at 100%, once the finish film
## is over, "finish" with its notice "finish_toast".

const SAID: String = "tidewell_said_"
const HILL: int = 6
const POLL_S: float = 1.5

var _wait: float = 8.0


func _init() -> void:
	name = "SeaLines"


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = POLL_S
	var world: Node = get_parent()
	var wren: Wren = world.get("wren") as Wren
	if wren == null or not wren.awake() or StoryScene.busy(world):
		return
	var here: int = Homeward.planet_index("tidewell")
	for moment: String in due(HubPlan.woken(HILL), Homeward.clean_share(here), Homeward.restored(here)):
		say(world, here, moment)


## The moments that have come and are not told yet.
static func due(hill_awake: bool, share: float, restored: bool) -> Array[String]:
	var out: Array[String] = []
	for m: Array in [["letter", hill_awake], ["three_quarters", share >= 0.75 and not restored], ["finish", restored]]:
		if bool(m[1]) and not Homeward.beat_done(SAID + str(m[0])):
			out.append(m[0])
	return out


static func say(world: Node, here: int, moment: String) -> void:
	Homeward.mark_beat(SAID + moment)
	StoryArc.speak(world, StoryArc._lines(here, moment))
	if moment == "finish":
		EventBus.toast.emit(TranslationServer.translate(str(StoryArc.block(here).get("finish_toast", ""))), "reward")
