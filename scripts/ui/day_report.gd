extends Control
class_name DayReport
## Nightfall: the day's tally, one line at a time (each number counts up with a tick), then the
## shark takes his cut and you see what's left to spend at dawn. Or what's left of your knees.

signal continued

const LINE_GAP := 0.42
const COUNT_TIME := 0.5

var report: Dictionary = {}
var rows: VBoxContainer
var sheet: PanelContainer
var big: Label
var foot: Label
var btn: Button
var _queue: Array = []        # [label text, amount, color, prefix]
var _t := 0.0
var _counting: Array = []     # [Label, from, to, prefix, t]
var _done := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.02, 0.04, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var over := bool(report.get("over", false))
	var won := bool(report.get("won", false))
	var edge := UiKit.RED if over else (UiKit.GOLD if won else UiKit.ROPE)
	var win := UiKit.paper(34)
	sheet = win
	win.rotation = deg_to_rad(0.8)
	win.custom_minimum_size = Vector2(640, 0)
	UiKit.anchor(win, Control.PRESET_CENTER, Vector2(-320, 0))
	win.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(win)
	var v := UiKit.vbox(8)
	win.add_child(v)
	var head := UiKit.tag((("PAYOFF  ·  DAY %d" if report.get("payoff", false) else "NIGHTFALL  ·  DAY %d") % int(report.get("day", 1))) + (("  ·  CALLED IT %s EARLY" % Num.duration(float(report.get("skipped", 0.0)))) if float(report.get("skipped", 0.0)) >= 1.0 else ""), UiKit.INK_SOFT, 13)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(UiKit.creditor(92))
	v.add_child(head)
	var t := UiKit.title(_headline(), 44, UiKit.RUST if over else (UiKit.MONEY_INK if won else UiKit.INK))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	v.add_child(UiKit.rule(Color(UiKit.INK, 0.25)))
	rows = UiKit.vbox(4)
	v.add_child(rows)
	v.add_child(UiKit.rule(Color(UiKit.INK, 0.25)))
	big = UiKit.title("", 36, UiKit.MONEY_INK)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.modulate.a = 0.0
	v.add_child(big)
	foot = UiKit.note("", 25, UiKit.INK_SOFT)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.custom_minimum_size = Vector2(600, 0)
	foot.modulate.a = 0.0
	v.add_child(foot)
	btn = UiKit.button(_button_text(), _continue, UiKit.M, UiKit.RED if over else UiKit.GREEN)
	btn.custom_minimum_size = Vector2(0, 62)
	btn.modulate.a = 0.0
	btn.disabled = true
	v.add_child(btn)
	_queue = [
		["Your sales and tips", float(report.get("hand", 0.0)), UiKit.CREAM, "+"],
		["Brought in by your crew", float(report.get("crew", 0.0)), UiKit.CREAM, "+"],
	]
	if float(report.get("stolen", 0.0)) >= 1.0:
		_queue.append(["Carried off by gulls", float(report.get("stolen", 0.0)), UiKit.MUTED, "-"])
	var gam := float(report.get("gamble", 0.0))
	if absf(gam) >= 1.0:
		_queue.append(["At Old Gus's table", absf(gam), UiKit.GREEN if gam > 0.0 else UiKit.RED, "+" if gam > 0.0 else "-"])
	_queue.append(["Sales and tips before bets", float(report.get("earned", 0.0)), UiKit.GREEN, "+"])
	_queue.append(["In the bank at nightfall", float(report.get("bank_before", 0.0)), UiKit.SAND, ""])
	_queue.append(["The shark's cut", float(report.get("due", 0.0)), UiKit.RED, "-"])
	if report.get("payoff", false):
		_queue = [
			["In the bank at dawn", float(report.bank_before), UiKit.SAND, ""],
			["Final payment", float(report.due), UiKit.RED, "-"],
			["Closing balance", float(report.bank_after), UiKit.GREEN, ""],
		]
	_t = 0.5
	Sfx.play("gull", -10.0, 0.8)

func _headline() -> String:
	if bool(report.get("won", false)):
		return "The loan is paid off"
	if bool(report.get("over", false)):
		return "He broke your knees"
	return "The shark got paid"

func _button_text() -> String:
	if bool(report.get("won", false)) or bool(report.get("over", false)):
		return "Start a new run"
	return "On to dawn"

## Any click (or space / enter) skips the tally to the end; once it's done, it continues.
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and not _done:
		_finish_now()
		accept_event()

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo:
		var k := (ev as InputEventKey).physical_keycode
		if k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			if _done:
				_continue()
			else:
				_finish_now()
			get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	for c in _counting:
		c[4] = minf(1.0, float(c[4]) + dt / COUNT_TIME)
		var k: float = ease(float(c[4]), 0.4)
		(c[0] as Label).text = "%s%s" % [c[3], Num.cash(lerpf(float(c[1]), float(c[2]), k))]
	_counting = _counting.filter(func(c: Array) -> bool: return float(c[4]) < 1.0)
	if _done:
		return
	_t -= dt
	if _t > 0.0:
		return
	if not _queue.is_empty():
		var q: Array = _queue.pop_front()
		_add_row(str(q[0]), float(q[1]), q[2], str(q[3]), true)
		_t = LINE_GAP
		return
	_reveal_end(true)

func _add_row(text: String, amount: float, color: Color, prefix: String, animate: bool) -> void:
	var h := UiKit.hbox(8)
	rows.add_child(h)
	var l := UiKit.note(text, 28, UiKit.INK_SOFT if color == UiKit.MUTED else UiKit.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var n := UiKit.title("%s%s" % [prefix, Num.cash(amount)], 27, _ink(color, prefix))
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(n)
	if animate:
		n.text = "%s%s" % [prefix, Num.cash(0.0)]
		_counting.append([n, 0.0, amount, prefix, 0.0])
		Sfx.play("coin" if prefix != "-" else "thud", -8.0, 0.9 + 0.05 * float(rows.get_child_count()))

func _reveal_end(animate: bool) -> void:
	_done = true
	var over := bool(report.get("over", false))
	var won := bool(report.get("won", false))
	if over:
		big.text = "Short by %s" % Num.cash(maxf(0.0, float(report.get("due", 0.0)) - float(report.get("bank_before", 0.0))))
		big.add_theme_color_override("font_color", UiKit.RUST)
		foot.text = "You made it %d day%s. Best ever: %d.\nYour pets, pearls and Golden Shells limp away with you. Everything else is his." % [int(report.get("day", 1)) - 1, "" if int(report.get("day", 1)) - 1 == 1 else "s", Game.empire.best_day]
		Sfx.play("fail", -2.0, 0.7)
		Sfx.play("splash", -4.0)
	elif won:
		big.text = "Free at last"
		foot.text = "Day %d. All %s paid back. The shark sends a fruit basket.\nStart again for the glory: your pets, pearls and Golden Shells come too." % [int(report.get("day", 1)), Num.cash(Catalog.LOAN_TOTAL)]
		Sfx.play("fanfare", 0.0)
	else:
		big.text = "%s to spend at dawn" % Num.cash(float(report.get("bank_after", 0.0)))
		foot.text = "Loan left: %s.  Tomorrow he wants %s.\nBuy at dawn. Keep enough to cover a slow day." % [Num.cash(float(report.get("loan_left", 0.0))), Num.cash(float(report.get("next_due", 0.0)))]
		Sfx.play("money", -4.0)
	btn.disabled = false
	_stamp("KNEES BROKEN" if over else ("PAID IN FULL" if won else "PAID"), UiKit.RUST if over else (UiKit.MONEY_INK if won else Color("2f5a3a")), animate)
	if animate:
		var tw := create_tween()
		tw.tween_property(big, "modulate:a", 1.0, 0.3)
		tw.tween_property(foot, "modulate:a", 1.0, 0.3)
		tw.tween_property(btn, "modulate:a", 1.0, 0.2)
	else:
		big.modulate.a = 1.0
		foot.modulate.a = 1.0
		btn.modulate.a = 1.0

## Chalk colours map to ink on the slip: money in is brown-gold, the shark's cut is rust.
func _ink(c: Color, prefix: String) -> Color:
	if c == UiKit.RED or prefix == "-":
		return UiKit.RUST
	if c == UiKit.GREEN or c == UiKit.GOLD or prefix == "+":
		return UiKit.MONEY_INK
	return UiKit.INK

func _stamp(text: String, color: Color, animate: bool) -> void:
	var s := UiKit.stamp(text, color, 56 if text.length() < 6 else 42)
	add_child(s)
	s.reset_size()
	s.global_position = Vector2(sheet.global_position.x + sheet.size.x * 0.5 - s.size.x * 0.5 + 70, rows.global_position.y + rows.size.y - s.size.y * 0.9)
	s.modulate.a = 0.82
	if animate:
		UiKit.thump(s, -11.0)
		s.create_tween().tween_property(s, "modulate:a", 0.82, 0.2).set_delay(0.2)
		Sfx.play("stamp", -2.0, 0.85)
		Sfx.play("thud", -6.0, 0.9)
	else:
		s.rotation = deg_to_rad(-11.0)

func _finish_now() -> void:
	while not _queue.is_empty():
		var q: Array = _queue.pop_front()
		_add_row(str(q[0]), float(q[1]), q[2], str(q[3]), false)
	for c in _counting:
		(c[0] as Label).text = "%s%s" % [c[3], Num.cash(float(c[2]))]
	_counting.clear()
	_reveal_end(false)

func _continue() -> void:
	if not _done:
		return
	Sfx.play("click", -6.0)
	continued.emit()
