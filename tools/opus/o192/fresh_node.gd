extends Node
## Phases (one per process):
##  seed      new game, first CD, two scratched copies of ID in the case, save, quit.
##  save      load, start one copy, real save_game(), quit.
##  close     load, start one copy, send WM_CLOSE_REQUEST to SaveManager (its quit save), quit.
##  kill      load, start one copy, SIGKILL itself without any save (a crash / power cut).
##  wait_kill load, accept a play while blocked (tree paused), save, SIGKILL while waiting.
##  kill_late load, start one copy on a live (manual=false) deck, let 30 frames and 0.5 s pass, SIGKILL.
##  check     load, print the ledger as one JSON line "O192 LEDGER {...}".

const Director := preload("res://audio/tunes_director.gd")
const ID := "dune_caravan"


func _phase() -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--phase="):
			return a.get_slice("=", 1)
	return ""


func _ready() -> void:
	var phase := _phase()
	Audio.music_enabled = true
	Settings.master_volume = 0.7
	Settings.music_volume = 0.55
	if phase == "seed":
		GameState.new_game()
		GameState.flags["songs"] = {"found": ["sunbaked"], "first_cd": true}
		Tunes.hold(ID)
		Tunes.hold(ID)
		print("O192 SAVED ", SaveManager.save_game(false))
		get_tree().quit(0)
		return
	if not SaveManager.load_game():
		print("O192 NO SAVE")
		get_tree().quit(2)
		return
	if phase == "check":
		print("O192 LEDGER ", JSON.stringify({"case": Tunes.held().count(ID), "plays": Tunes.play_count(ID),
			"stat": int(GameState.stats.get("scratched_cds_played", 0)), "found": Tunes.is_found(ID)}))
		get_tree().quit(0)
		return
	var deck: Node = Director.new()
	deck.set("manual", phase != "kill_late")
	add_child(deck)
	deck.call("set_context", "play")
	if phase == "wait_kill":
		get_tree().paused = true
		print("O192 ACCEPTED ", deck.call("play_once", ID), " busy ", deck.call("scratch_busy"))
		print("O192 SAVED ", SaveManager.save_game(false))
		OS.kill(OS.get_process_id())
		return
	print("O192 STARTED ", deck.call("play_once", ID), " scratch=", deck.get("scratch"))
	match phase:
		"save":
			print("O192 SAVED ", SaveManager.save_game())
			get_tree().quit(0)
		"close":
			SaveManager.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
			get_tree().quit(0)
		"kill":
			OS.kill(OS.get_process_id())
		"kill_late":
			for i: int in 30:
				await get_tree().process_frame
			await get_tree().create_timer(0.5).timeout
			print("O192 STILL PLAYING ", deck.get("scratch"))
			OS.kill(OS.get_process_id())
