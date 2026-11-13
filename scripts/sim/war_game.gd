extends GambleGame
class_name WarGame
## War, the casino way: you and Gus each turn over one card, high card wins even money (aces high).
## On a tie you choose: SURRENDER (lose half your bet) or GO TO WAR (double your bet, three cards
## are burned, one more card each: you win if yours is equal or higher; you then win your raise and
## your first bet pushes; lose and both bets are gone).
## Cards are 0..51: rank = c % 13 + 2 (2..14, 14 = ace), suit = c / 13.

const SUITS := ["spades", "hearts", "diamonds", "clubs"]
const RANKS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]

var deck: Array = []
var player_card := -1
var dealer_card := -1
var tied := false

func id() -> String:
	return "war"

func title() -> String:
	return "WAR"

func rules() -> String:
	return "High card wins, aces high. On a tie: surrender half your bet, or double it and go to war."

func actions(can_raise: bool) -> Array:
	if tied:
		var a := [["surrender", "SURRENDER (lose half)"]]
		if can_raise:
			a.push_front(["war", "GO TO WAR (double it)"])
		return a
	return [["deal", "DEAL"]]

static func rank(c: int) -> int:
	return c % 13 + 2

static func suit(c: int) -> int:
	return c / 13

static func card_name(c: int) -> String:
	return "%s of %s" % [RANKS[c % 13], SUITS[suit(c)]]

static func short_name(c: int) -> String:
	return RANKS[c % 13]

func _draw(rng: RandomNumberGenerator) -> int:
	if deck.size() < 8:
		deck = range(52)
		for i in range(deck.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t: int = deck[i]
			deck[i] = deck[j]
			deck[j] = t
	return int(deck.pop_back())

func act(action: String, rng: RandomNumberGenerator) -> Dictionary:
	match action:
		"deal":
			if tied:
				return {"ok": false, "msg": "", "delta": 0.0, "done": false}
			var p := _draw(rng)
			var d := _draw(rng)
			return resolve_deal(p, d)
		"surrender":
			if not tied:
				return {"ok": false, "msg": "", "delta": 0.0, "done": true}
			tied = false
			busy = false
			return {"ok": true, "msg": "You fold. Gus takes half.", "delta": -floor(bet * 0.5), "done": true, "result": "surrender"}
		"war":
			if not tied:
				return {"ok": false, "msg": "", "delta": 0.0, "done": true}
			var burned: Array = [_draw(rng), _draw(rng), _draw(rng)]
			var p2 := _draw(rng)
			var d2 := _draw(rng)
			var out := resolve_war(p2, d2)
			out["burned"] = burned
			return out
	return {"ok": false, "msg": "", "delta": 0.0, "done": not busy}

## One turn of the cards (split out so tests can pick them).
func resolve_deal(p: int, d: int) -> Dictionary:
	player_card = p
	dealer_card = d
	var out := {"ok": true, "player": p, "dealer": d, "delta": 0.0, "done": true, "result": ""}
	if rank(p) > rank(d):
		out.result = "win"
		out.delta = bet
		out.msg = "%s beats %s. You win." % [card_name(p), card_name(d)]
	elif rank(p) < rank(d):
		out.result = "lose"
		out.delta = -bet
		out.msg = "%s beats your %s." % [card_name(d), card_name(p)]
	else:
		tied = true
		busy = true
		out.done = false
		out.result = "tie"
		out.msg = "Two %ss. It's a tie. Surrender, or go to war?" % RANKS[p % 13]
	return out

func resolve_war(p: int, d: int) -> Dictionary:
	player_card = p
	dealer_card = d
	tied = false
	busy = false
	var out := {"ok": true, "player": p, "dealer": d, "done": true, "war": true}
	if rank(p) >= rank(d):
		out.result = "win"
		out.delta = bet          # the raise pays even money, the first bet pushes
		out.msg = "War! Your %s takes his %s." % [card_name(p), card_name(d)]
	else:
		out.result = "lose"
		out.delta = -2.0 * bet   # both bets gone
		out.msg = "War! His %s takes your %s. Both bets are his." % [card_name(d), card_name(p)]
	return out

func forfeit() -> float:
	var d: float = -floor(bet * 0.5) if tied else 0.0   # walking out on a tie = surrender
	tied = false
	busy = false
	return d
