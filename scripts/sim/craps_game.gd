extends GambleGame
class_name CrapsGame
## Shooting dice, pass-line rules (street craps, you're the shooter, Gus fades you):
##   Come-out roll: 7 or 11 is a "natural" (you win), 2, 3 or 12 is "craps" (you lose).
##   Anything else (4, 5, 6, 8, 9, 10) becomes the POINT. Keep rolling: hit the point again
##   before a 7 and you win; roll a 7 first ("seven out") and you lose. Pays even money.

var point := 0

func id() -> String:
	return "dice"

func title() -> String:
	return "SHOOT DICE"

func rules() -> String:
	return "Come-out: 7 or 11 wins, 2, 3 or 12 loses. Anything else is your point: hit it again before a 7. Even money."

func actions(_can_raise: bool) -> Array:
	return [["shoot", "ROLL AGAIN" if point > 0 else "SHOOT"]]

func act(action: String, rng: RandomNumberGenerator) -> Dictionary:
	if action != "shoot":
		return {"ok": false, "msg": "", "delta": 0.0, "done": not busy}
	return resolve(rng.randi_range(1, 6), rng.randi_range(1, 6))

## The rules for one roll (split out so tests can pick the dice).
func resolve(d1: int, d2: int) -> Dictionary:
	var t := d1 + d2
	var out := {"ok": true, "msg": "", "dice": [d1, d2], "total": t, "delta": 0.0, "done": false, "result": "roll", "point": point}
	if point == 0:
		if t == 7 or t == 11:
			out.result = "win"
			out.msg = "%d! A natural. You win." % t
		elif t in [2, 3, 12]:
			out.result = "lose"
			out.msg = "%d. Craps." % t if t != 2 else "Snake eyes. Craps."
		else:
			point = t
			busy = true
			out.result = "point"
			out.point = t
			out.msg = "The point is %d. Hit it again before a 7." % t
			return out
	else:
		if t == point:
			out.result = "win"
			out.msg = "%d! You hit your point." % t
		elif t == 7:
			out.result = "lose"
			out.msg = "Seven out."
		else:
			out.msg = "%d. Still looking for %d." % [t, point]
			return out
	out.delta = bet if out.result == "win" else -bet
	out.done = true
	point = 0
	busy = false
	return out

func forfeit() -> float:
	point = 0
	return super.forfeit()
