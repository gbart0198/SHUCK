extends Control
class_name GambleUI
## Sitting at Old Gus's table. A strip along the bottom (the table stays in view above it): pick a
## game, pick a bet (up to all of today's haul), play. Each action animates on the GambleTable,
## then the round settles through Game.gamble_settle. Leaving mid-round forfeits (GambleGame.forfeit).

signal left

const SHARES := [[0.1, "10%"], [0.25, "25%"], [0.5, "HALF"], [1.0, "ALL IN"]]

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
	var p := UiKit.panel(Color(UiKit.PANEL, 0.94), UiKit.ROPE)
	p.custom_minimum_size = Vector2(900, 0)
	UiKit.anchor(p, Control.PRESET_CENTER_BOTTOM, Vector2(-450, -20))
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(p)
	var v := UiKit.vbox(8)
	p.add_child(v)
	var head := UiKit.hbox(10)
	v.add_child(head)
	head.add_child(UiKit.tag(Gamble.NAME.to_upper(), UiKit.GOLD, 16))
	quip_lbl = UiKit.label("", 17, UiKit.CREAM)
	quip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(quip_lbl)
	leave_b = UiKit.button("", leave, 15, UiKit.BTN)
	leave_b.custom_minimum_size = Vector2(170, 36)
	head.add_child(leave_b)
	game_row = UiKit.hbox(8)
	v.add_child(game_row)
	for g in Gamble.GAMES:
		var gid: String = g[0]
		var b := UiKit.button(g[1], func() -> void: pick_game(gid), 17, UiKit.BLUE)
		b.custom_minimum_size = Vector2(170, 42)
		game_row.add_child(b)
		game_buttons[gid] = b
	rules_lbl = UiKit.label("", 14, UiKit.MUTED)
	rules_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(rules_lbl)
	v.add_child(UiKit.wave(UiKit.BORDER, 8))
	var bet_row := UiKit.hbox(10)
	v.add_child(bet_row)
	var bv := UiKit.vbox(0)
	bv.custom_minimum_size = Vector2(230, 0)
	bet_row.add_child(bv)
	bv.add_child(UiKit.tag("YOUR BET", UiKit.SAND, 12))
	bet_lbl = UiKit.title("", 34, UiKit.GOLD)
	bv.add_child(bet_lbl)
	share_row = UiKit.hbox(6)
	share_row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bet_row.add_child(share_row)
	for s in SHARES:
		var k: float = s[0]
		var b := UiKit.button(s[1], func() -> void: set_share(k), 15, UiKit.BTN)
		b.custom_minimum_size = Vector2(90, 40)
		share_row.add_child(b)
		share_buttons.append(b)
	max_lbl = UiKit.label("", 13, UiKit.MUTED)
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
	msg_lbl = UiKit.label("", 18, UiKit.CREAM)
	msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mv.add_child(msg_lbl)
	tally_lbl = UiKit.label("", 14, UiKit.MUTED)
	mv.add_child(tally_lbl)
	pick_game(game_id)
	quip_lbl.text = Gamble.quip("greet" if Game.empire.gamble_max() >= 1.0 else "broke")
	Game.changed.connect(_refresh)

func _process(dt: float) -> void:
	_age += dt

func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("use") and _age > 0.25:   # not the same E press that sat you down
		leave()
		get_viewport().set_input_as_handled()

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
		UiKit.paint(game_buttons[k], UiKit.GOLD if k == id else UiKit.BLUE)
	_refresh()

func set_share(k: float) -> void:
	if game.busy:
		return
	share = k
	Sfx.play("click", -12.0, 0.9 + k * 0.3)
	_refresh()

func _bet_now() -> float:
	return floor(Game.empire.gamble_max() * share)

func _refresh() -> void:
	if not is_inside_tree() or game == null:
		return
	var e := Game.empire
	if not game.busy:
		bet = _bet_now()
	bet_lbl.text = Num.cash(bet)
	max_lbl.text = "Today's haul %s  ·  you can bet up to %s" % [Num.cash(e.gamble_haul()), Num.cash(e.gamble_max())]
	for i in share_buttons.size():
		var b := share_buttons[i]
		b.disabled = game.busy or animating
		UiKit.paint(b, UiKit.GOLD if is_equal_approx(float(SHARES[i][0]), share) else UiKit.BTN)
	for k in game_buttons.keys():
		(game_buttons[k] as Button).disabled = game.busy or animating
	for c in act_row.get_children():
		act_row.remove_child(c)
		c.queue_free()
	var can_raise := e.cash >= bet * 2.0
	for a in game.actions(can_raise):
		var aid: String = a[0]
		var b := UiKit.button(a[1], func() -> void: play(aid), 18, UiKit.GREEN if aid != "surrender" else UiKit.RED)
		b.custom_minimum_size = Vector2(210, 50)
		b.disabled = animating or (not game.busy and bet < 1.0)
		act_row.add_child(b)
	leave_b.text = "FORFEIT & LEAVE [%s]" % Settings.key("use") if game.busy else "LEAVE TABLE [%s]" % Settings.key("use")
	var g := e.day_gamble
	tally_lbl.text = ("At the table today: %s%s" % ["+" if g >= 0.0 else "-", Num.cash(absf(g))]) if absf(g) >= 1.0 else ""

## Press an action button: lock the bet (if this starts a round), play it on the table, then settle.
func play(action: String) -> void:
	if animating:
		return
	var e := Game.empire
	if not game.busy:
		bet = _bet_now()
		if bet < 1.0:
			quip_lbl.text = Gamble.quip("broke")
			Sfx.play("fail", -10.0)
			return
		game.bet = bet
	var res := game.act(action, e.rng)
	last = res
	if not bool(res.get("ok", false)):
		return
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
	var delta := float(res.get("delta", 0.0))
	if delta != 0.0:
		Game.gamble_settle(delta)
		if table:
			table.react(delta > 0.0)
			Fx.float_text(table.get_parent(), table.global_position + Vector3(0, 1.6, -0.3), ("+" if delta > 0.0 else "-") + Num.cash(absf(delta)), UiKit.GREEN if delta > 0.0 else UiKit.RED, 64, 1.4, 1.4)
		quip_lbl.text = Gamble.quip("player_won" if delta > 0.0 else "player_lost")
	else:
		var r := str(res.get("result", ""))
		if r == "point":
			quip_lbl.text = Gamble.quip("point")
		elif r == "tie":
			quip_lbl.text = Gamble.quip("tie")
		elif bool(res.get("done", false)):
			quip_lbl.text = "\"Push. Nobody's happy.\""
	_refresh()

## Put the result on the table; returns how long to wait before revealing it.
func _show(res: Dictionary, action: String) -> float:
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
