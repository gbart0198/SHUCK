extends RefCounted
class_name Gamble
## Old Gus's table: the list of games and what he grumbles. Add a game here (and its GambleGame
## script) and it shows up at the table. The money rules live in Empire (gamble_max, gamble_settle).

const GAMES := [
	["dice", "SHOOT DICE"],
	["war", "WAR"],
	["blackjack", "BLACKJACK"],
]

static func make(id: String) -> GambleGame:
	match id:
		"dice": return CrapsGame.new()
		"war": return WarGame.new()
		"blackjack": return BlackjackGame.new()
	return null

const NAME := "Old Gus"

const QUIPS := {
	"greet": ["Sit. Don't touch the bait.", "You smell like money. Barely.", "Forty years on this dock. I've seen sharper knives than you lose.", "Well? Put some cash down or stop breathing my air."],
	"broke": ["Come back when you've hauled something in.", "No haul, no game. Go rake.", "I don't play for seaweed."],
	"player_won": ["Hmph. Beginner's tide.", "The sea giveth. Don't get used to it.", "Lucky. Luck runs out, kid.", "...Fine. Take it."],
	"player_lost": ["Heh. Thanks for the beer money.", "The house always wins. I'm the house.", "Another one for my retirement boat.", "Tough luck. Not for me, though."],
	"point": ["Go on then. Roll.", "Seven's coming. I can feel it in my knee.", "Sweat a little. It's good for you."],
	"bj_turn": ["Hit or stand. I haven't got all night.", "Feeling brave?", "Careful. Twenty-two is a long way down."],
	"tie": ["A tie. You got the guts to double it?", "Well well. War, or run home?"],
	"leave": ["Off you go.", "Back to your clams.", "Bring more next time."],
}

static func quip(kind: String, rng: RandomNumberGenerator = null) -> String:
	var list: Array = QUIPS.get(kind, [""])
	var i := randi() % list.size() if rng == null else rng.randi() % list.size()
	return "“%s”" % list[i]
