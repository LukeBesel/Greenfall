extends GutTest
## Juno's place beside Lumi, on foot and at the hover-sled's speed.

const STEP := 1.0 / 60.0

var lumi: Node3D
var bot: GlimBot


func before_each() -> void:
	lumi = Node3D.new()
	add_child_autofree(lumi)
	bot = GlimBot.new()
	add_child_autofree(bot)
	bot.set_process(false)
	bot.target = lumi
	bot.snap_to_target()


func _gap() -> float:
	return bot.global_position.distance_to(bot._follow_point())


## The farthest he falls behind in two seconds at this speed.
func _ride(speed: float) -> float:
	var farthest := 0.0
	for i: int in 120:
		lumi.position.x += speed * STEP
		bot._process(STEP)
		farthest = maxf(farthest, _gap())
	return farthest


func test_juno_stays_with_lumi_at_sled_speed(speed: float = use_parameters([30.0, 48.0])) -> void:
	assert_lt(_ride(speed), 2.51, "no farther back than the camera's own lag")
	for i: int in 90:
		bot._process(STEP)
	assert_lt(_gap(), 0.05, "and comes to rest at the shoulder")


func test_a_walk_still_lets_him_trail_softly() -> void:
	assert_between(_ride(4.7), 0.3, 1.0)
