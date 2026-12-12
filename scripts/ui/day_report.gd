extends Control
class_name DayReport
## Nightfall: the outcome first, the ledger behind a toggle. The default view names the
## one key result (what's left to spend, what's still owed, or what's left of your
## knees), one forward line, and one scrip reward line, with a clear way onward. The
## full tally (sales, crew, gulls, Gus's table, the shark's cut), the scrip sources and
## the run stats live one click away under "Show breakdown", in a compact ledger that
## scrolls within a viewport-based cap so the slip (and its stamp) never outgrow the
## window. Reports from before scrip existed simply show no scrip rows.

signal continued

const COUNT_TIME := 0.5

var report: Dictionary = {}
var rows: VBoxContainer
var ledger_scroll: ScrollContainer
var sheet: PanelContainer
var big: Label
var foot: Label
var btn: Button
var details_box: VBoxContainer
var details_toggle: Button
var _stamp_ctrl: Control
var stamp_layer: Control
const STAMP_ANGLE := -11.0
var _stamp_text := ""
var _stamp_color := Color.WHITE
var _stamp_animated := true
var _queue: Array = []        # cash rows: [label text, amount, color, prefix]
var _details_open := false
var _breakdown_built := false
var _ledger_fitted := false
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
	var win := UiKit.paper(28)
	sheet = win
	win.rotation = deg_to_rad(0.8)
	var w := _sheet_width()
	win.custom_minimum_size = Vector2(w, 0)
	UiKit.anchor(win, Control.PRESET_CENTER, Vector2(-w * 0.5, 0))
	win.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(win)
	var v := UiKit.vbox(6)
	win.add_child(v)
	var head := UiKit.tag((("PAYOFF  ·  DAY %d" if report.get("payoff", false) else "NIGHTFALL  ·  DAY %d") % int(report.get("day", 1))) + (("  ·  CALLED IT %s EARLY" % Num.duration(float(report.get("skipped", 0.0)))) if float(report.get("skipped", 0.0)) >= 1.0 else ""), UiKit.INK_SOFT)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(UiKit.creditor(72))
	v.add_child(head)
	var t := UiKit.title(_headline(), UiKit.L, UiKit.RUST if over else (UiKit.MONEY_INK if won else UiKit.INK))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	v.add_child(UiKit.rule(Color(UiKit.INK, 0.25)))
	big = UiKit.title("", UiKit.M, UiKit.MONEY_INK)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	big.modulate.a = 0.0
	v.add_child(big)
	foot = UiKit.label("", UiKit.S, UiKit.INK_SOFT)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.custom_minimum_size = Vector2(w - 40.0, 0)
	foot.modulate.a = 0.0
	v.add_child(foot)
	btn = UiKit.button(_button_text(), _continue, UiKit.S, UiKit.RED if over else UiKit.GREEN)
	btn.custom_minimum_size = Vector2(0, 56)
	btn.modulate.a = 0.0
	btn.disabled = true
	v.add_child(btn)
	details_toggle = UiKit.button("Show breakdown", _on_toggle, UiKit.S, UiKit.ORANGE)
	details_toggle.custom_minimum_size = Vector2(0, 44)
	details_toggle.modulate.a = 0.0
	details_toggle.disabled = true
	v.add_child(details_toggle)
	details_box = UiKit.vbox(4)
	details_box.visible = false
	v.add_child(details_box)
	details_box.add_child(UiKit.rule(Color(UiKit.INK, 0.25)))
	ledger_scroll = ScrollContainer.new()
	ledger_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ledger_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	ledger_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_scroll.custom_minimum_size = Vector2(0, _ledger_cap())
	details_box.add_child(ledger_scroll)
	rows = UiKit.vbox(2)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_scroll.add_child(rows)
	# Transparent overlay: a PanelContainer fits every child to its rect, so this
	# tracks the sheet through every layout pass and the stamp needs no manual sync.
	stamp_layer = Control.new()
	stamp_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(stamp_layer)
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

## The sheet fits the window: full width on small game resolutions, 640 wide otherwise.
func _sheet_width() -> float:
	var vw := 1600.0
	var vp := get_viewport_rect()
	if vp.size.x > 0.0:
		vw = vp.size.x
	return clampf(vw - 48.0, 420.0, 640.0)

## The ledger never outgrows the window: a share of the viewport height, so the slip
## and its stamp stay on screen even with every row (gulls, Gus, scrip) present.
func _ledger_cap() -> float:
	var vh := 900.0
	var vp := get_viewport_rect()
	if vp.size.y > 0.0:
		vh = vp.size.y
	return clampf(vh * 0.36, 140.0, 340.0)

## Shrink the scroller to its content (up to the cap) so short ledgers leave no gap.
func _fit_ledger() -> void:
	if not is_instance_valid(ledger_scroll) or not is_instance_valid(rows):
		return
	var content := rows.get_combined_minimum_size().y
	ledger_scroll.custom_minimum_size = Vector2(0, clampf(content, 1.0, _ledger_cap()))

func _scrip_detail() -> Dictionary:
	var sd: Variant = report.get("scrip_detail", {})
	return sd if typeof(sd) == TYPE_DICTIONARY else {}

## One scrip subtotal row, no dollars, with a compact source breakdown underneath.
## Part of the breakdown behind the toggle. Skipped entirely for legacy reports.
## Returns false when there was nothing to show.
func _add_scrip_total(animate: bool) -> bool:
	var gain := int(report.get("scrip_gain", 0))
	var detail := _scrip_detail()
	if gain <= 0 and detail.is_empty():
		return false
	var h := UiKit.hbox(8)
	rows.add_child(h)
	var l := UiKit.label("Harbor scrip", UiKit.S, UiKit.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	var n := UiKit.title("+%d scrip" % gain, UiKit.S, UiKit.MONEY_INK)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.size_flags_horizontal = Control.SIZE_SHRINK_END
	h.add_child(n)
	if not detail.is_empty():
		var bits: Array[String] = []
		for k in detail.keys():
			bits.append("%s +%d" % [str(k), int(detail[k])])
		var sub := UiKit.label(" · ".join(bits), UiKit.XS, UiKit.INK_SOFT)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(sub)
	if animate:
		Sfx.play("coin", -8.0, 1.2)
	return true

## Tonight's scrip reward as one line, or "" when there is nothing to show.
func _scrip_line() -> String:
	var gain := int(report.get("scrip_gain", 0))
	var chest := int(report.get("scrip", 0))
	if gain <= 0 and chest <= 0 and _scrip_detail().is_empty():
		return ""
	return "+%d scrip tonight   ·   %d banked" % [gain, chest]

## Run stats and the keep-your-gear note. Ledger-only: never part of the default view.
func _breakdown_note() -> String:
	if bool(report.get("over", false)):
		return "Days paid: %d   ·   Best: %d\nScrip earned this run: %d   ·   Banked: %d\nKeep your gear, training, robotics, shells, pearls and pets." % [int(report.get("day", 1)) - 1, Game.empire.best_day, int(report.get("run_scrip", int(report.get("scrip_gain", 0)))), int(report.get("scrip", 0))]
	if bool(report.get("won", false)):
		return "Run %d, day %d. All %s paid back.\nScrip earned this run: %d   ·   Banked: %d\nKeep your gear, training, robotics, shells, pearls and pets." % [Game.empire.runs, int(report.get("day", 1)), Num.cash(Catalog.LOAN_TOTAL), int(report.get("run_scrip", int(report.get("scrip_gain", 0)))), int(report.get("scrip", 0))]
	return ""

func _headline() -> String:
	if bool(report.get("won", false)):
		return "The loan is paid off"
	if bool(report.get("over", false)):
		return "He broke your knees"
	return "The shark got paid"

func _button_text() -> String:
	if bool(report.get("won", false)) or bool(report.get("over", false)):
		return "Back to Boathouse"
	return "On to dawn"

## The breakdown is settled once every row is built and every counter has landed.
func _breakdown_settled() -> bool:
	return _breakdown_built and _counting.is_empty()

## The toggle builds every row at once: one layout pass, then all counters tick
## together for half a second. No seconds-long staged reveal after the click.
func _on_toggle() -> void:
	if not _done:
		return
	_details_open = not _details_open
	details_box.visible = _details_open
	details_toggle.text = "Hide breakdown" if _details_open else "Show breakdown"
	if _details_open:
		_build_breakdown()
		_ledger_fitted = false
		_fit_ledger()

func _build_breakdown() -> void:
	if _breakdown_built:
		return
	_breakdown_built = true
	while not _queue.is_empty():
		var q: Array = _queue.pop_front()
		_add_row(str(q[0]), float(q[1]), q[2], str(q[3]), true)
	if not _add_scrip_total(true):
		Sfx.play("coin", -8.0, 1.0)
	var note := _breakdown_note()
	if note != "":
		var n := UiKit.label(note, UiKit.XS, UiKit.INK_SOFT)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(n)

## Any click (or space / enter) reveals the outcome; a second skip finishes the
## counters mid-flight. Space (or the button) continues once there is nothing left
## to reveal. Clicks never continue, so a skip tap can't leak through to dawn.
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
		if not _done:
			_finish_now()
			accept_event()
		elif _details_open and not _breakdown_settled():
			_finish_now()
			accept_event()

func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and (ev as InputEventKey).pressed and not (ev as InputEventKey).echo:
		var k := (ev as InputEventKey).physical_keycode
		if k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			if _done and (not _details_open or _breakdown_settled()):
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
	if not _done:
		_t -= dt
		if _t > 0.0:
			return
		_reveal_end(true)
		return
	if _details_open and _breakdown_built and not _ledger_fitted and _breakdown_settled():
		_ledger_fitted = true
		_fit_ledger()

## Compact ledger rows: body-size labels and amounts so the full tally stays short.
func _add_row(text: String, amount: float, color: Color, prefix: String, animate: bool) -> void:
	var h := UiKit.hbox(8)
	rows.add_child(h)
	var l := UiKit.label(text, UiKit.S, UiKit.INK_SOFT if color == UiKit.MUTED else UiKit.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	var n := UiKit.title("%s%s" % [prefix, Num.cash(amount)], UiKit.S, _ink(color, prefix))
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.size_flags_horizontal = Control.SIZE_SHRINK_END
	h.add_child(n)
	if animate:
		n.text = "%s%s" % [prefix, Num.cash(0.0)]
		_counting.append([n, 0.0, amount, prefix, 0.0])

func _reveal_end(animate: bool) -> void:
	_done = true
	var over := bool(report.get("over", false))
	var won := bool(report.get("won", false))
	var sweet := _scrip_line()
	if over:
		big.text = "Short by %s" % Num.cash(maxf(0.0, float(report.get("due", 0.0)) - float(report.get("bank_before", 0.0))))
		big.add_theme_color_override("font_color", UiKit.RUST)
		foot.text = sweet
		Sfx.play("fail", -2.0, 0.7)
		Sfx.play("splash", -4.0)
	elif won:
		big.text = "Free at last"
		foot.text = sweet
		Sfx.play("fanfare", 0.0)
	else:
		big.text = "%s to spend at dawn" % Num.cash(float(report.get("bank_after", 0.0)))
		var loan := "Loan left: %s.  Tomorrow he wants %s." % [Num.cash(float(report.get("loan_left", 0.0))), Num.cash(float(report.get("next_due", 0.0)))]
		foot.text = loan if sweet == "" else loan + "\n" + sweet
		Sfx.play("money", -4.0)
	btn.disabled = false
	details_toggle.disabled = false
	_stamp_text = "KNEES BROKEN" if over else ("PAID IN FULL" if won else "PAID")
	_stamp_color = UiKit.RUST if over else (UiKit.MONEY_INK if won else Color("2f5a3a"))
	_stamp_animated = animate
	_place_stamp()
	if animate:
		var tw := create_tween()
		tw.tween_property(big, "modulate:a", 1.0, 0.3)
		tw.tween_property(foot, "modulate:a", 1.0, 0.3)
		tw.parallel().tween_property(btn, "modulate:a", 1.0, 0.2)
		tw.parallel().tween_property(details_toggle, "modulate:a", 0.85, 0.2)
	else:
		big.modulate.a = 1.0
		foot.modulate.a = 1.0
		btn.modulate.a = 1.0
		details_toggle.modulate.a = 0.85

## Chalk colours map to ink on the slip: money in is brown-gold, the shark's cut is rust.
func _ink(c: Color, prefix: String) -> Color:
	if c == UiKit.RED or prefix == "-":
		return UiKit.RUST
	if c == UiKit.GREEN or c == UiKit.GOLD or prefix == "+":
		return UiKit.MONEY_INK
	return UiKit.INK

## The stamp is pinned to the overlay's top-right with anchors, so it tracks the
## sheet through every layout pass with no timing dependency. Rotation-aware
## offsets keep the whole tilted stamp inside the slip: legible on paper, clear
## of the centered fish.
func _place_stamp() -> void:
	if _stamp_text == "" or not is_instance_valid(stamp_layer):
		return
	if is_instance_valid(_stamp_ctrl):
		return
	_stamp_ctrl = UiKit.stamp(_stamp_text, _stamp_color, UiKit.L if _stamp_text.length() < 6 else UiKit.M)
	# In the tree first: only then is the themed min size valid to measure.
	stamp_layer.add_child(_stamp_ctrl)
	_stamp_ctrl.reset_size()
	_stamp_ctrl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	# If the stamp ever outgrows its anchor box, grow left/down so the pinned
	# right and top edges never leave the slip.
	_stamp_ctrl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_stamp_ctrl.grow_vertical = Control.GROW_DIRECTION_END
	var sz := _stamp_ctrl.size
	var ang := deg_to_rad(STAMP_ANGLE)
	var ox := (sz.x * absf(cos(ang)) + sz.y * absf(sin(ang)) - sz.x) * 0.5
	var oy := (sz.x * absf(sin(ang)) + sz.y * absf(cos(ang)) - sz.y) * 0.5
	var margin := 14.0
	_stamp_ctrl.pivot_offset = sz * 0.5
	_stamp_ctrl.offset_left = -sz.x - ox - margin
	_stamp_ctrl.offset_right = -ox - margin
	_stamp_ctrl.offset_top = oy + margin
	_stamp_ctrl.offset_bottom = oy + margin + sz.y
	_stamp_ctrl.modulate.a = 0.82
	if _stamp_animated:
		UiKit.thump(_stamp_ctrl, STAMP_ANGLE)
		_stamp_ctrl.create_tween().tween_property(_stamp_ctrl, "modulate:a", 0.82, 0.2).set_delay(0.2)
		Sfx.play("stamp", -2.0, 0.85)
		Sfx.play("thud", -6.0, 0.9)
	else:
		_stamp_ctrl.rotation = deg_to_rad(STAMP_ANGLE)

func _finish_now() -> void:
	if not _done:
		_reveal_end(false)
		return
	# The unopened breakdown waits for its toggle; only finish live counters.
	if not _details_open:
		return
	for c in _counting:
		(c[0] as Label).text = "%s%s" % [c[3], Num.cash(float(c[2]))]
	_counting.clear()

func _continue() -> void:
	if not _done:
		return
	Sfx.play("click", -6.0)
	continued.emit()
