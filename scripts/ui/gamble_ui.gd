extends Control
class_name GambleUI
## Sitting at Old Gus's table. A strip along the bottom (the table stays in view above it): pick a
## game, pick a bet (up to all of today's haul), play. Wagers settle before the table animation. Leaving mid-round forfeits (GambleGame.forfeit).

signal left

const SHARES := [[0.1, "10%"], [0.25, "25%"], [0.5, "Half"], [1.0, "All in"]]

var table: GambleTable
var game: GambleGame
var game_id := "dice"
var bet := 0.0
var share := 0.25
var animating := false
var quip_lbl: Label
var rules_lbl: Label
var bet_lbl: Label
var max_lbl: Label
var msg_lbl: Label
var tally_lbl: Label
var game_row: HBoxContainer
var share_row: HBoxContainer
var act_row: HBoxContainer
var leave_b: Button
var game_buttons: Dictionary = {}
var share_buttons: Array[Button] = []
var _age := 0.0
var last: Dictionary = {}     # the last action's result (for tests)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	var p := UiKit.panel()
	p.custom_minimum_size = Vector2(976, 0)
	UiKit.anchor(p, Control.PRESET_CENTER_BOTTOM, Vector2(-488, -24))
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(p)
	var v := UiKit.vbox(7)
	p.add_child(v)
	var head := UiKit.hbox(10)
	v.add_child(head)
	head.add_child(UiKit.title(Gamble.NAME, UiKit.M, UiKit.CREAM))
	head.add_child(UiKit.rule(Color(UiKit.SAND, 0.4), 1, 26))
	quip_lbl = UiKit.label("", UiKit.S, UiKit.SAND)
	quip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(quip_lbl)
	leave_b = UiKit.button("", leave, UiKit.S, UiKit.BTN)
	leave_b.custom_minimum_size = Vector2(170, 36)
	head.add_child(leave_b)
	game_row = UiKit.hbox(8)
	v.add_child(game_row)
	for g in Gamble.GAMES:
		var gid: String = g[0]
		var b := UiKit.button(str(g[1]).capitalize(), func() -> void: pick_game(gid), UiKit.S, UiKit.BLUE)
		b.custom_minimum_size = Vector2(170, 42)
		game_row.add_child(b)
		game_buttons[gid] = b
	rules_lbl = UiKit.label("", UiKit.S, UiKit.MUTED)
	rules_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(rules_lbl)
	v.add_child(UiKit.rule(Color("3f5858")))
	var bet_row := UiKit.hbox(10)
	v.add_child(bet_row)
	var bv := UiKit.vbox(0)
	bv.custom_minimum_size = Vector2(166, 0)
	bet_row.add_child(bv)
	bv.add_child(UiKit.tag("YOUR BET", UiKit.SAND))
	bet_lbl = UiKit.title("", UiKit.L, UiKit.GOLD)
	bv.add_child(bet_lbl)
	share_row = UiKit.hbox(6)
	share_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bet_row.add_child(share_row)
	for s in SHARES:
		var k: float = s[0]
		var b := UiKit.button(s[1], func() -> void: set_share(k), UiKit.S, UiKit.BTN)
		b.custom_minimum_size = Vector2(90, 40)
		share_row.add_child(b)
		share_buttons.append(b)
	max_lbl = UiKit.label("", UiKit.XS, UiKit.MUTED)
	max_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	max_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	max_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bet_row.add_child(max_lbl)
	var bottom := UiKit.hbox(10)
	v.add_child(bottom)
	act_row = UiKit.hbox(8)
	bottom.add_child(act_row)
	var mv := UiKit.vbox(2)
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(mv)
	msg_lbl = UiKit.label("", UiKit.S, UiKit.CREAM)
	msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mv.add_child(msg_lbl)
	tally_lbl = UiKit.label("", UiKit.XS, UiKit.MUTED)
	mv.add_child(tally_lbl)
	pick_game(game_id)
	_gus("greet" if Game.empire.gamble_max() >= 1.0 else "broke")
	Game.changed.connect(_refresh)

func _process(dt: float) -> void:
	_age += dt

func _unhandled_input(_ev: InputEvent) -> void:
	pass   # leaving is the avatar's use key now (Avatar.leave_table)

## Gus doesn't talk, he grumbles: each reaction is a little old-man noise and a nod.
const GUS_SOUNDS := {"greet": "gus_hmm", "broke": "gus_bah", "player_won": "gus_hmph", "player_lost": "gus_laugh", "point": "gus_hmm",
	"tie": "gus_grumble", "bj_turn": "gus_tsk", "push": "gus_hmm", "leave": "gus_bah"}

func _gus(kind: String) -> void:
	quip_lbl.text = Gamble.quip(kind) if Gamble.QUIPS.has(kind) else ""
	Sfx.play(str(GUS_SOUNDS.get(kind, "gus_hmm")), -3.0, randf_range(0.93, 1.06))
	if table:
		table.mutter()

func pick_game(id: String) -> void:
	if game != null and game.busy:
		return
	game_id = id
	game = Gamble.make(id)
	if table:
		table.clear_cards()
		table.clear_dice()
	msg_lbl.text = ""
	rules_lbl.text = game.rules()
	for k in game_buttons.keys():
		UiKit.tab_style(game_buttons[k], k == id)
	_refresh()

func set_share(k: float) -> void:
	if game.busy:
		return
	share = k
	Sfx.play("click", -12.0, 0.9 + k * 0.3)
	_refresh()

func _bet_now() -> float:
	return floor(Game.empire.gamble_max() * share)

func _sentence(s: String) -> String:
	# "DOUBLE DOWN" -> "Double down": brighten only the first letter
	var t := s.strip_edges().to_lower()
	if t.is_empty():
		return t
	return t.left(1).to_upper() + t.substr(1)

func _refresh() -> void:
	if not is_inside_tree() or game == null:
		return
	var e := Game.empire
	if not game.busy:
		bet = _bet_now()
	bet_lbl.text = Num.cash(bet)
	max_lbl.text = "Today’s haul    %s\nAvailable to bet    %s" % [Num.cash(e.gamble_haul()), Num.cash(e.gamble_max())]
	for i in share_buttons.size():
		var b := share_buttons[i]
		b.disabled = game.busy or animating
		UiKit.paint(b, UiKit.GOLD if is_equal_approx(float(SHARES[i][0]), share) else UiKit.BTN)
	for k in game_buttons.keys():
		(game_buttons[k] as Button).disabled = game.busy or animating
	for c in act_row.get_children():
		act_row.remove_child(c)
		c.queue_free()
	var can_raise := e.gamble_max() >= bet * 2.0
	for a in game.actions(can_raise):
		var aid: String = a[0]
		var b := UiKit.button(_sentence(str(a[1])), func() -> void: play(aid), UiKit.S, UiKit.GREEN if aid != "surrender" else UiKit.RED)
		b.custom_minimum_size = Vector2(210, 50)
		b.disabled = animating or (not game.busy and bet < 1.0)
		act_row.add_child(b)
	var use_icon := Settings.glyph("use") if Settings.pad_active else ""
	leave_b.icon = load(use_icon) if use_icon != "" else null
	leave_b.add_theme_constant_override("icon_max_width", 30)
	leave_b.text = ("Forfeit & leave" if game.busy else "Leave table") + ("" if use_icon != "" else "   [%s]" % Settings.key("use"))
	var g := e.day_gamble
	tally_lbl.text = ("Table balance   %s%s" % ["+" if g >= 0.0 else "-", Num.cash(absf(g))]) if absf(g) >= 1.0 else ""

## Press an action button: lock the bet (if this starts a round), play it on the table, then settle.
func play(action: String) -> void:
	if animating:
		return
	var e := Game.empire
	if not game.busy:
		bet = _bet_now()
		if bet < 1.0:
			_gus("broke")
			Sfx.play("fail", -10.0)
			return
		game.bet = bet
	var res := game.act(action, e.rng)
	last = res
	if not bool(res.get("ok", false)):
		return
	# Resolve the wager before the animation: even the last roll of the day counts.
	var delta := float(res.get("delta", 0.0))
	e.table_forfeit = (-floor(bet * 0.5) if game is WarGame else -bet) if game.busy else 0.0
	if delta != 0.0:
		e.gamble_settle(delta)
	Game.write_save()
	animating = true
	_refresh()
	var wait := 0.3
	if table:
		wait = _show(res, action)
	await get_tree().create_timer(wait).timeout
	animating = false
	if not is_inside_tree():
		return
	msg_lbl.text = str(res.get("msg", ""))
	if delta != 0.0:
		Sfx.play("money" if delta > 0.0 else "fail", -4.0)
		Game.changed.emit()
		if table:
			table.react(delta > 0.0)
			Fx.float_text(table.get_parent(), table.global_position + Vector3(0, 1.6, -0.3), ("+" if delta > 0.0 else "-") + Num.cash(absf(delta)), UiKit.GREEN if delta > 0.0 else UiKit.RED, 1.4, 1.4)
		_gus("player_won" if delta > 0.0 else "player_lost")
	else:
		var r := str(res.get("result", ""))
		if r == "point":
			_gus("point")
		elif r == "tie":
			_gus("tie")
		elif r == "turn":
			_gus("bj_turn")
		elif bool(res.get("done", false)):
			_gus("push")
	_refresh()

## Put the result on the table; returns how long to wait before revealing it.
func _show(res: Dictionary, action: String) -> float:
	if res.has("bj"):
		if action == "deal":
			table.clear_cards()
			table.clear_dice()
		var t := 0.0
		for c in res.get("new", []):
			var spec: Array = c
			t = table.deal_card(int(spec[0]), str(spec[1]), int(spec[2]), bool(spec[3]), t * 0.6)
		if bool(res.get("reveal", false)):
			t = table.flip_hole(t * 0.6 + 0.1)
		return t + 0.25
	if res.has("dice"):
		return table.roll_dice(res.dice) + 0.2
	if action == "deal":
		table.clear_cards()
		table.clear_dice()
		table.deal_card(int(res.player), "player", 0)
		return table.deal_card(int(res.dealer), "dealer", 0, true, 0.45) + 0.2
	if action == "war":
		var t := 0.0
		var burned: Array = res.get("burned", [])
		for i in burned.size():
			t = table.deal_card(int(burned[i]), "burn", i, false, 0.15 * float(i))
		table.deal_card(int(res.player), "player", 1, true, t)
		return table.deal_card(int(res.dealer), "dealer", 1, true, t + 0.45) + 0.2
	return 0.3

## Walk away. Mid-round that forfeits the bet (or half of it on a War tie).
func leave() -> void:
	if animating:
		return
	if game != null and game.busy:
		var d := game.forfeit()
		if d != 0.0:
			Game.gamble_settle(d)
	if table:
		table.clear_cards()
		table.clear_dice()
	Sfx.play("click", -8.0)
	left.emit()
