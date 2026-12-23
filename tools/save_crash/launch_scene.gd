extends Node
## O011: stands in for the slice scene during a rocket launch. SaveManager.save_game
## refuses to gather while the current scene reports `launching`, as in the game.

var launching: bool = false
