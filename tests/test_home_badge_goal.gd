extends GutTest
## [home-badge] Codex audit check 3: the home badge shows only while the card's goal is at home.

const HOME := Vector3(0, 0, 0)


func test_no_goal_no_home_badge() -> void:
	assert_false(Waypoint.home_goal(null, HOME + Vector3(1, 0, 0)), "no goal: no home badge")


func test_goal_far_from_home_no_badge() -> void:
	var home := Vector3(0, 100, 0)
	assert_false(Waypoint.home_goal(Vector3(0, 100, 0).rotated(Vector3.RIGHT, 0.5), home), "goal elsewhere: no second arrow")


func test_goal_at_home_shows_badge() -> void:
	var home := Vector3(0, 100, 0)
	assert_true(Waypoint.home_goal(home + Vector3(5, 0, 0), home), "goal in the home yard: badge may show")


func test_no_home_site_no_badge() -> void:
	assert_false(Waypoint.home_goal(Vector3(1, 0, 0), Vector3.ZERO), "planet with no home site")
