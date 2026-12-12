extends GambleGame
class_name BlackjackGame
## Blackjack against Old Gus. You and Gus get two cards each (his second face down). Hit to take a
## card, stand to let him play, or double down on your first two cards (double the bet, exactly one
## more card). Over 21 busts. Gus draws to 16 and stands on every 17. A natural blackjack pays 3 to 2,
## other wins pay even money, ties push. Cards are 0..51 like WarGame.

var deck: Array = []
var player: Array = []
var dealer: Array = []
var doubled := false

func id() -> String:
	return "blackjack"

func title() -> String:
	return "BLACKJACK"

func rules() -> String:
	return "Get closer to 21 than Gus without going over. He stands on 17. Blackjack pays 3 to 2."

func actions(can_raise: bool) -> Array:
	if not busy:
		return [["deal", "DEAL"]]
	var a := [["hit", "HIT"], ["stand", "STAND"]]
	if can_raise and player.size() == 2:
		a.append(["double", "DOUBLE DOWN"])
	return a

## Blackjack value of a card: 2..10, faces 10, aces 11 (hand_value softens them).
static func card_value(c: int) -> int:
	var r := c % 13
	if r == 12:
		return 11
	return mini(r + 2, 10)

static func hand_value(cards: Array) -> int:
	var total := 0
	var aces := 0
	for c in cards:
		total += card_value(int(c))
		if int(c) % 13 == 12:
			aces += 1
	while total > 21 and aces > 0:
		total -= 10
		aces -= 1
	return total

static func natural(cards: Array) -> bool:
	return cards.size() == 2 and hand_value(cards) == 21

func _draw(rng: RandomNumberGenerator) -> int:
	if deck.size() < 15:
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
			if busy:
				return _nope()
			return start([_draw(rng), _draw(rng), _draw(rng), _draw(rng)])
		"hit":
			if not busy:
				return _nope()
			return hit(_draw(rng), rng)
		"stand":
			if not busy:
				return _nope()
			return _dealer_turn([], rng)
		"double":
			if not busy or player.size() != 2:
				return _nope()
			doubled = true
			var c := _draw(rng)
			player.append(c)
			var dealt := [[c, "player", player.size() - 1, true]]
			if hand_value(player) > 21:
				return _settle("bust", dealt, false)
			return _dealer_turn(dealt, rng)
	return _nope()

func _nope() -> Dictionary:
	return {"ok": false, "msg": "", "delta": 0.0, "done": not busy, "bj": true}

## Deal from fixed cards: you, Gus, you, Gus (his second card face down). Split out for tests.
func start(cards: Array) -> Dictionary:
	player = [cards[0], cards[2]]
	dealer = [cards[1], cards[3]]
	doubled = false
	busy = true
	var dealt := [[cards[0], "player", 0, true], [cards[1], "dealer", 0, true], [cards[2], "player", 1, true], [cards[3], "dealer", 1, false]]
	if natural(player) or natural(dealer):
		return _settle("natural", dealt, true)
	var out := _out(dealt, false)
	out.result = "turn"
	out.msg = "You have %d. Gus shows %s." % [hand_value(player), WarGame.short_name(int(dealer[0]))]
	return out

func hit(c: int, rng: RandomNumberGenerator = null) -> Dictionary:
	player.append(c)
	var dealt := [[c, "player", player.size() - 1, true]]
	var v := hand_value(player)
	if v > 21:
		return _settle("bust", dealt, false)
	if v == 21 and rng != null:
		return _dealer_turn(dealt, rng)
	var out := _out(dealt, false)
	out.result = "turn"
	out.msg = "%s. You have %d." % [WarGame.card_name(c), v]
	return out

func _dealer_turn(dealt: Array, rng: RandomNumberGenerator) -> Dictionary:
	while hand_value(dealer) < 17:
		var c := _draw(rng)
		dealer.append(c)
		dealt.append([c, "dealer", dealer.size() - 1, true])
	return _settle("showdown", dealt, true)

## Money: bet × (1.5 for a natural, 1 for a win, 0 for a push, -1 for a loss), ×2 if doubled.
func _settle(how: String, dealt: Array, reveal: bool) -> Dictionary:
	busy = false
	var p := hand_value(player)
	var d := hand_value(dealer)
	var stake := bet * (2.0 if doubled else 1.0)
	var out := _out(dealt, reveal)
	out.done = true
	if how == "bust":
		out.result = "lose"
		out.delta = -stake
		out.msg = "%d. You bust." % p
	elif natural(player) and not natural(dealer):
		out.result = "win"
		out.delta = floor(bet * 1.5)
		out.msg = "Blackjack! Pays 3 to 2."
	elif natural(dealer) and not natural(player):
		out.result = "lose"
		out.delta = -stake
		out.msg = "Gus turns over blackjack."
	elif d > 21:
		out.result = "win"
		out.delta = stake
		out.msg = "Gus busts with %d. You win with %d." % [d, p]
	elif p > d:
		out.result = "win"
		out.delta = stake
		out.msg = "Your %d beats his %d." % [p, d]
	elif p < d:
		out.result = "lose"
		out.delta = -stake
		out.msg = "His %d beats your %d." % [d, p]
	else:
		out.result = "push"
		out.delta = 0.0
		out.msg = "Both %d. Push." % p
	return out

func _out(dealt: Array, reveal: bool) -> Dictionary:
	return {"ok": true, "msg": "", "delta": 0.0, "done": false, "result": "", "bj": true, "new": dealt, "reveal": reveal,
		"player_total": hand_value(player), "dealer_total": hand_value(dealer)}

## Walking away mid-hand loses the bet.
func forfeit() -> float:
	var d: float = -bet * (2.0 if doubled else 1.0) if busy else 0.0
	busy = false
	return d