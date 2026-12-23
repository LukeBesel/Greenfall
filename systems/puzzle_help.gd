class_name PuzzleHelp
## Settings > Puzzles. A puzzle asks here how forgiving it should be, and offers its own way to be
## finished for the player: `can_skip_step(def) -> bool` and `skip_step(def) -> void` on the node
## that runs it. A skip ends the step the way playing it does, so rewards and saves are the same.


static func easier() -> bool:
	return Settings.puzzle_help >= Access.Puzzles.EASIER


static func can_skip() -> bool:
	return Settings.puzzle_help == Access.Puzzles.SKIP


## A time window or a distance the player has to hit: `more` times as large when puzzles are easier.
static func wider(x: float, more: float = 1.75) -> float:
	return x * more if easier() else x
