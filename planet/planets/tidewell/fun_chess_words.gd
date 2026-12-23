extends RefCounted
## The game by bottle (fun_chess.gd): Hedda of the Tern Light plays White, Jory of the Old Ferry
## Dock plays Black. They are not speaking. The moves are a real short game, Légal's mate: White
## gives the queen away, 6... Ke7 is the only move Black has left, and 7. Nd5 is mate.


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


## One per bottle, in the order they are found. uci: the move, for the board.
static func bottles() -> Array[Dictionary]:
	return [
		{"uci": "e2e4", "title": _t("White pawn to e4"), "body": _t("Jory,\n\nthis is not a letter. We are not speaking. It is a move.\n\nThe board is still on its crate at Corran Rig, where you walked off in the middle of Sunday. The rig crew will move the pieces for us. They made them, so be polite.\n\nMy second knight is missing. I am using a rubber duck until somebody owns up.\n\nHedda, Tern Light")},
		{"uci": "e7e5", "title": _t("Black pawn to e5"), "body": _t("Hedda,\n\nI did not walk off. I left, slowly, with my hat on.\n\nMy pawn is standing right in front of yours, so that it can't get any ideas.\n\nI know nothing about a knight. And I have thrown your bottle back in the sea. I don't keep letters from people I'm not speaking to.\n\nJory, Old Ferry Dock")},
		{"uci": "g1f3", "title": _t("White knight to f3"), "body": _t("Jory,\n\nthen yours goes back in the sea too. Now we are even.\n\nThis is the knight I still have. It is looking at your pawn. It doesn't think much of it.\n\nYour bottle took five months. The mail boat takes a day. But then Olga would know that we write, and we don't.\n\nHedda")},
		{"uci": "d7d6", "title": _t("Black pawn to d6"), "body": _t("Hedda,\n\nthis pawn looks after the other pawn. That is called a plan. You should get one.\n\nI thought about it all autumn. I also painted the dock, so don't imagine I was only thinking about you.\n\nThere was a crab in your bottle. It seemed glad to be out of the conversation.\n\nJory")},
		{"uci": "f1c4", "title": _t("White bishop to c4"), "body": _t("Jory,\n\nmy bishop has a lovely view of your king from there.\n\nThe crab was a present. You're welcome.\n\nI have looked at your dock through the telescope. You missed a bit, on the left, behind the ladder. I was not looking for you. You were just in front of it. On Tuesday you waved.\n\nHedda")},
		{"uci": "c8g4", "title": _t("Black bishop to g4"), "body": _t("Hedda,\n\nnow your knight can't move, because your queen is standing behind it. I read about it in a book. You could try one, instead of other people's docks.\n\nI have painted the bit behind the ladder. It needed doing anyway.\n\nThat was not a wave. That was a wasp.\n\nJory")},
		{"uci": "b1c3", "title": _t("White duck to c3"), "body": _t("Jory,\n\nthe duck has moved. The crew say it squeaked when it landed. They are very fond of it. That makes four years, and still nobody has owned up.\n\nIt was a long winter. Not many boats come past the light now. I counted two, and one of them was a door.\n\nI saw the wasp again on Tuesday. I waved back at it.\n\nHedda")},
		{"uci": "g7g6", "title": _t("Black pawn to g6"), "body": _t("Hedda,\n\nit is a small move. I had a better one, but I spilled tea on it.\n\nThe dock is quiet. In the evenings I play your side as well, to see what you will do. You never do it.\n\nI have looked in the rules. There is nothing in them about ducks. I looked twice, because I had the time.\n\nThe wasp says hello.\n\nJory")},
		{"uci": "f3e5", "title": _t("White knight takes the pawn on e5"), "body": _t("Jory,\n\nyes, I know what was standing behind that knight. Yes, I looked. No, I have not been drinking the lamp oil.\n\nI expect you will have something to say about this. Please use a big bottle.\n\nHedda")},
		{"uci": "g4d1", "title": _t("Black bishop takes the QUEEN on d1"), "body": _t("HEDDA!\n\nYour queen! I read your letter eleven times to be sure. Then I ran round the dock. Then I told everybody. There are only four of us left, so it didn't take long.\n\nSeven years I have waited for this. I shall be unbearable.\n\nAre you all right, though? It isn't like you. If you are ill, light the lamp twice. I'll be looking.\n\nJory")},
		{"uci": "c4f7", "title": _t("White bishop takes the pawn on f7. Check."), "body": _t("Jory,\n\nI am not ill. But I lit the lamp twice, to see if you really would be looking. You were on the dock before I got to the window.\n\nNow count the squares your king can go to. Take your time. It won't take much.\n\nThey have written to me about the last ferry. I told them I can't leave. I am in the middle of a game.\n\nHedda")},
		{"uci": "e8e7", "title": _t("Black king to e7"), "body": _t("Hedda,\n\nit is the only square I have. I counted for a week and it stayed one.\n\nI can see your next move. I think I saw it when I took the queen. You will make it, and then the game is over, and I have no reason to go and look at the water in the morning.\n\nSo here is your knight. I took it that Sunday, so that you would have to write and ask for it back. You did, for nine years. I copied out every letter before I threw it in.\n\nIt is your move. There is no hurry.\n\nJory")},
	]


## What is rolled up inside the duck.
static func note() -> Dictionary:
	return {"title": _t("White duck to d5. Checkmate."), "body": _t("Jory,\n\nI have had this move ready since you took my queen. I never sent it. If I win, you stop writing.\n\nI knew about the knight. It was sticking out of your pocket.\n\nThey have put us on the ferry on Friday, and I asked for the seat next to yours. Bring the letters. I'll bring something to talk about that isn't chess.\n\nWhoever finds this: I put the pieces back to the start, so that you had to read it all first. I hope you made the move for me. I would like to have won.\n\nHedda")}


## What Lumi sees on the board after `moves` moves.
static func look(moves: int) -> String:
	return [
		_t("A chess board on a crate, all set up. The pieces are caps, nuts, taps and spark plugs. One white knight is a rubber duck.\n\nNobody has moved yet."),
		_t("One white pawn has gone forward. It looks lonely."),
		_t("Two bottle caps, nose to nose. Neither of them is going to say sorry first."),
		_t("A white knight is out. It is a tap. It is a very good tap."),
		_t("Black has a plan now. It is two bottle caps."),
		_t("The white bishop is staring down the whole board at Black's king."),
		_t("Black's bishop is leaning on the white knight. The white queen stands right behind it."),
		_t("The duck has moved. It sits on c3 as if it had always been a horse."),
		_t("A small move for Black. There is a tea stain on g6."),
		_t("The white knight has jumped away and left the white queen standing there. That can't be right."),
		_t("The white queen lies beside the board. It takes a moment to see that White isn't worried."),
		_t("Check. Black's king has one square left. Count them again: one."),
		_t("Black's king stands on e7. There is nothing left to do but win.\n\nThe duck is looking at d5."),
		_t("Checkmate, by a duck.\n\nBlack's king is lying down. It doesn't look unhappy about it."),
	][clampi(moves, 0, 13)]


static func slate_waiting() -> String:
	return _t("On the slate: \"Waiting for the post.\"")


static func slate_missing(islands: String) -> String:
	return _t("On the slate: \"No bottle yet from %s.\"") % islands


static func who_wrote(k: int) -> String:
	return _t("B O T T L E   %d   O F   %d") % [k + 1, bottles().size()]
