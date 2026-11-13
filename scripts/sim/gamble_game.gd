extends RefCounted
class_name GambleGame
## One game at Old Gus's table. Rules only: no nodes. The table (GambleTable) shows what happened and
## the UI (GambleUI) offers the buttons. To add a game: extend this, then list it in Gamble.GAMES.
##
## Money: the bet is never taken up front. When a round settles, act() returns a non-zero "delta"
## (cash won or lost) and the UI hands it to Game.gamble_settle(). While busy is true a round is in
## progress: the bet is locked, and walking away forfeits it (forfeit()).

var bet := 0.0
var busy := false

func id() -> String:
	return ""

func title() -> String:
	return ""

## One or two lines on how it plays, shown at the table.
func rules() -> String:
	return ""

## The buttons for right now: [[action id, label], ...]. can_raise: the bank covers a doubled bet.
func actions(_can_raise: bool) -> Array:
	return []

## Do an action. Returns at least {ok, msg, delta, done}; games add their own fields (dice, cards...).
func act(_action: String, _rng: RandomNumberGenerator) -> Dictionary:
	return {"ok": false, "msg": "", "delta": 0.0, "done": true}

## What walking away mid-round costs (negative), then the round is over.
func forfeit() -> float:
	var d: float = -bet if busy else 0.0
	busy = false
	return d
