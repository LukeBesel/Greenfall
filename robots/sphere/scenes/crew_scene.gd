class_name CrewScene
extends RefCounted
## One small scene among the robots near Lumi: somebody waves, two lend a hand, one naps by a lamp.
## CrewScenes casts it and steps it. A scene only shows: it never changes a robot's job, hopper, path
## to work or claims, and it may move only robots with nothing to do (CrewScenes.spare), a few metres,
## with go_near(). The moment a robot gets work the scene lets it go.

var stage: CrewScenes
var who: Array[Dictionary] = []     ## the units in it (SphereCrew's records), at least one
var t: float = 0.0                  ## seconds since it began


## Who plays, out of the robots with a body ([]: not now). Called on a scene that is not on yet, so it
## must be cheap: look at `near`, no routes and no physics rays.
func cast(_near: Array[Dictionary], _lumi: Vector3) -> Array[Dictionary]:
	return []


func begin() -> void:
	pass


## One frame. false: it is over.
func step(_delta: float) -> bool:
	return false


## Always called at the end, also when it is cut short: put away props, let go of heads and lights.
func end() -> void:
	pass


## Whether robot `u` may still be in it. A scene for robots at work says so for itself.
func holds(u: Dictionary) -> bool:
	return CrewScenes.spare(u)


## Seconds before the same scene may be cast again.
func pause_s() -> float:
	return 40.0


## Whether it takes one of CrewScenes.MAX_ON places. false only for a quiet one that lasts for minutes
## (the night's rest), or it would keep every other scene off; it must then keep its own number small.
func takes_place() -> bool:
	return true


func body(i: int) -> SphereBot:
	return who[i]["bot"] as SphereBot


func look(i: int) -> RobotVisual:
	return body(i).visual as RobotVisual


## A free robot drives a few metres and stops there.
func go_near(i: int, p: Vector3) -> void:
	body(i).go_to_point(p)
