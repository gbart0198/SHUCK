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
var kicker: Label
var scrip_lbl: Label
var hero_row: HBoxContainer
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
	var win := UiKit.paper(28)
	sheet = win
	win.rotation = deg_to_rad(0.8)
	var w := _sheet_width()
	var min_h := _sheet_height()
	win.custom_minimum_size = Vector2(w, min_h)
	UiKit.anchor(win, Control.PRESET_CENTER, Vector2(-w * 0.5, -min_h * 0.5))
	# Top-anchored: the slip grows downward when the breakdown opens, so the header never jumps.
	win.grow_vertical = Control.GROW_DIRECTION_END
	add_child(win)
	var v := UiKit.vbox(6)
	win.add_child(v)
	# Header row: the collector beside the night. The stamp floats top-right on its own layer.
	var head_row := UiKit.hbox(10)
	v.add_child(head_row)
	head_row.add_child(UiKit.creditor(52))
	var day_lbl := UiKit.label(_day_text(), UiKit.XS, UiKit.INK_SOFT)
	day_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(day_lbl)
	if not over:
		var t := UiKit.title(_headline(), UiKit.L, UiKit.INK)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(t)
	hero_row = UiKit.hbox(10)
	hero_row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(hero_row)
	kicker = UiKit.label("", UiKit.S, UiKit.INK)
	kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	kicker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	kicker.modulate.a = 0.0
	kicker.visible = false
	hero_row.add_child(kicker)
	big = UiKit.title("", UiKit.M, UiKit.MONEY_INK)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	big.modulate.a = 0.0
	hero_row.add_child(big)
	foot = UiKit.label("", UiKit.S, UiKit.INK_SOFT)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.custom_minimum_size = Vector2(w - 40.0, 0)
	foot.modulate.a = 0.0
	v.add_child(foot)
	v.add_child(UiKit.rule(UiKit.RULE_INK))
	scrip_lbl = UiKit.label("", UiKit.XS, UiKit.INK_SOFT)
	scrip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	scrip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scrip_lbl.modulate.a = 0.0
	v.add_child(scrip_lbl)
	# Pins the buttons at a consistent y: slack stays here, never above the buttons.
	var spring := UiKit.spacer(0, 0)
	spring.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(spring)
	btn = UiKit.button(_button_text(), _continue, UiKit.S, UiKit.GREEN)
	btn.custom_minimum_size = Vector2(0, 56)
	btn.modulate.a = 0.0
	btn.disabled = true
	v.add_child(btn)
	details_toggle = UiKit.button("Show breakdown", _on_toggle, UiKit.XS, UiKit.BTN)
	UiKit.paint_flat(details_toggle, Color(0, 0, 0, 0), Color(UiKit.INK, 0.35), UiKit.INK, 1)
	details_toggle.custom_minimum_size = Vector2(0, 40)
	details_toggle.modulate.a = 0.0
	details_toggle.disabled = true
	v.add_child(details_toggle)
	var hint := UiKit.Hint.new(UiKit.XS, UiKit.INK_SOFT)
	hint.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(hint)
	hint.show_text("Space or [A] to continue")
	details_box = UiKit.vbox(6)
	details_box.visible = false
	v.add_child(details_box)
	details_box.add_child(UiKit.rule(UiKit.RULE_INK))
	ledger_scroll = ScrollContainer.new()
	ledger_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ledger_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	ledger_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_scroll.custom_minimum_size = Vector2(0, _ledger_cap())
	details_box.add_child(ledger_scroll)
	# Right inset so the scrollbar never collides with the value column.
	var inset := MarginContainer.new()
	inset.add_theme_constant_override("margin_right", 12)
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ledger_scroll.add_child(inset)
	rows = UiKit.vbox(6)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_child(rows)
	# Transparent overlay: a PanelContainer fits every child to its rect, so this
	# tracks the sheet through every layout pass and the stamp needs no manual sync.
	stamp_layer = Control.new()
	stamp_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(stamp_layer)
	# Ledger rows: [label, amount, prefix, value size]. The opening dawn row and the
	# closing left-to-spend row bookend the night so the tally reconciles to the hero.
	var hand := float(report.get("hand", 0.0))
	var crew := float(report.get("crew", 0.0))
	if report.get("payoff", false):
		_queue = [
			["In the bank at dawn", float(report.get("bank_before", 0.0)), "", UiKit.S],
			["Final payment", float(report.get("due", 0.0)), "-", UiKit.S],
			["Closing balance", float(report.get("bank_after", 0.0)), "", UiKit.M],
		]
	else:
		_queue = []
		var dawn := _dawn_cash()
		if dawn >= 0.0:
			_queue.append(["In the bank at dawn", dawn, "", UiKit.S])
		_queue.append(["Your sales and tips", hand, "+", UiKit.S])
		_queue.append(["Brought in by your crew", crew, "+", UiKit.S])
		if float(report.get("stolen", 0.0)) >= 1.0:
			_queue.append(["Carried off by gulls", float(report.get("stolen", 0.0)), "-", UiKit.S])
		var gam := float(report.get("gamble", 0.0))
		if absf(gam) >= 1.0:
			_queue.append(["At Old Gus's table", absf(gam), "+" if gam > 0.0 else "-", UiKit.S])
		_queue.append(["Earned before bets", float(report.get("earned", 0.0)), "+", UiKit.S])
		_queue.append(["In the bank at nightfall", float(report.get("bank_before", 0.0)), "", UiKit.S])
		_queue.append(["The shark's cut", float(report.get("due", 0.0)), "-", UiKit.S])
		_queue.append(["Left to spend at dawn", float(report.get("bank_after", 0.0)), "", UiKit.M])
	_t = 0.5
	Sfx.play("gull", -10.0, 0.8)

## The sheet fits the window: full width on small game resolutions, 640 wide otherwise.
func _sheet_width() -> float:
	var vw := 1600.0
	var vp := get_viewport_rect()
	if vp.size.x > 0.0:
		vw = vp.size.x
	return clampf(vw - 48.0, 420.0, 640.0)

## Minimum slip height: the closed slip always fills this, so the buttons sit at a
## consistent y above the fold; the breakdown grows past it downward.
func _sheet_height() -> float:
	var vh := 900.0
	var vp := get_viewport_rect()
	if vp.size.y > 0.0:
		vh = vp.size.y
	return clampf(vh - 420.0, 440.0, 560.0)

## "Nightfall · day 43", with the early-call note when the crew fast-forwarded.
func _day_text() -> String:
	var s := "Nightfall · day %d" % int(report.get("day", 1))
	if float(report.get("skipped", 0.0)) >= 1.0:
		s += " · Called it %s early" % Num.duration(float(report.get("skipped", 0.0)))
	return s

## Cash in the bank at dawn, derived from tonight's takings, or -1 when the report
## predates the breakdown keys (the opening row is skipped then).
func _dawn_cash() -> float:
	for k in ["earned", "bank_before", "gamble", "stolen"]:
		if not report.has(k):
			return -1.0
	return float(report.get("bank_before", 0.0)) - float(report.get("earned", 0.0)) - float(report.get("gamble", 0.0)) + float(report.get("stolen", 0.0))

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
	var n := UiKit.title("+%d scrip" % gain, UiKit.S, UiKit.SEA_DEEP)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.size_flags_horizontal = Control.SIZE_SHRINK_END
	h.add_child(n)
	if not detail.is_empty():
		var bits: Array[String] = []
		for k in detail.keys():
			bits.append("%s +%d" % [str(k), int(detail[k])])
		var sub := UiKit.label(" · ".join(bits), UiKit.XS, UiKit.INK_SOFT)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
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
	return "+%d scrip tonight · %d in the chest" % [gain, chest]

## Run stats and the keep-your-gear note. Ledger-only: never part of the default view.
## Two lines at most; the scrip tally already has its own receipt row above.
func _breakdown_note() -> String:
	if bool(report.get("over", false)):
		return "Days paid: %d · Best: %d\nKeep your gear, training, robotics, shells, pearls and pets." % [int(report.get("day", 1)) - 1, Game.empire.best_day]
	if bool(report.get("won", false)):
		return "Run %d, day %d. All %s paid back.\nKeep your gear, training, robotics, shells, pearls and pets." % [Game.empire.runs, int(report.get("day", 1)), Num.cash(Catalog.LOAN_TOTAL)]
	return ""

func _headline() -> String:
	if bool(report.get("won", false)):
		return "The loan is paid off"
	if bool(report.get("over", false)):
		return "He broke your knees"
	return "The shark got paid"

func _button_text() -> String:
	if bool(report.get("won", false)) or bool(report.get("over", false)):
		return "Back to the Boathouse"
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
		_add_row(str(q[0]), float(q[1]), str(q[2]), true, int(q[3]))
		if str(q[0]) == "Earned before bets":
			rows.add_child(UiKit.rule(UiKit.RULE_INK))
	if not _add_scrip_total(true):
		Sfx.play("coin", -8.0, 1.0)
	var note := _breakdown_note()
	if note != "":
		var n := UiKit.label(note, UiKit.XS, UiKit.INK_SOFT)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rows.add_child(n)
	rows.add_child(UiKit.spacer(0, 24))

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
## Queue entries are [label, amount, prefix, value size]; the value column shares one
## right edge per the leader style.
func _add_row(text: String, amount: float, prefix: String, animate: bool, size := UiKit.S) -> void:
	var h := UiKit.hbox(8)
	rows.add_child(h)
	var l := UiKit.label(text, UiKit.S, UiKit.INK)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(l)
	var n := UiKit.title("%s%s" % [prefix, Num.cash(amount)], size, _ink(text, prefix))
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
		# No headline: the hero carries the loss, left-aligned clear of the stamp.
		hero_row.alignment = BoxContainer.ALIGNMENT_BEGIN
		kicker.text = "Short by"
		kicker.add_theme_font_size_override("font_size", UiKit.S)
		kicker.add_theme_color_override("font_color", UiKit.INK)
		kicker.visible = true
		big.add_theme_font_size_override("font_size", UiKit.M)
		big.add_theme_color_override("font_color", UiKit.RUST)
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		big.text = Num.cash(maxf(0.0, float(report.get("due", 0.0)) - float(report.get("bank_before", 0.0))))
		foot.add_theme_color_override("font_color", UiKit.INK_SOFT)
		foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		foot.text = "He wanted %s · you had %s" % [Num.cash(float(report.get("due", 0.0))), Num.cash(float(report.get("bank_before", 0.0)))]
		var lines: Array[String] = []
		if sweet != "":
			lines.append(sweet)
		lines.append("Run over. Your tools, training and scrip stay.")
		scrip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		scrip_lbl.text = "\n".join(lines)
		Sfx.play("fail", -2.0, 0.7)
		Sfx.play("splash", -4.0)
	elif won:
		kicker.text = "Paid back"
		kicker.add_theme_font_size_override("font_size", UiKit.XS)
		kicker.add_theme_color_override("font_color", UiKit.INK_SOFT)
		kicker.visible = true
		big.add_theme_font_size_override("font_size", UiKit.L)
		big.add_theme_color_override("font_color", UiKit.MONEY_INK)
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		big.text = Num.cash(Catalog.LOAN_TOTAL)
		foot.text = ""
		scrip_lbl.text = sweet
		Sfx.play("fanfare", 0.0)
	else:
		kicker.visible = false
		big.add_theme_font_size_override("font_size", UiKit.M)
		big.add_theme_color_override("font_color", UiKit.MONEY_INK)
		big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		big.text = "%s to spend at dawn" % Num.cash(float(report.get("bank_after", 0.0)))
		foot.add_theme_color_override("font_color", UiKit.INK)
		foot.text = "Loan left: %s · Tomorrow he wants %s" % [Num.cash(float(report.get("loan_left", 0.0))), Num.cash(float(report.get("next_due", 0.0)))]
		scrip_lbl.text = sweet
		Sfx.play("money", -4.0)
	btn.disabled = false
	details_toggle.disabled = false
	_stamp_text = "KNEES BROKEN" if over else ("PAID IN FULL" if won else "PAID")
	_stamp_color = UiKit.RUST if over else (UiKit.MONEY_INK if won else Color("2f5a3a"))
	_stamp_animated = animate
	_place_stamp()
	if animate:
		var tw := create_tween()
		tw.tween_property(kicker, "modulate:a", 1.0, 0.3)
		tw.tween_property(big, "modulate:a", 1.0, 0.3)
		tw.tween_property(foot, "modulate:a", 1.0, 0.3)
		tw.tween_property(scrip_lbl, "modulate:a", 1.0, 0.3)
		tw.parallel().tween_property(btn, "modulate:a", 1.0, 0.2)
		tw.parallel().tween_property(details_toggle, "modulate:a", 1.0, 0.2)
	else:
		kicker.modulate.a = 1.0
		big.modulate.a = 1.0
		foot.modulate.a = 1.0
		scrip_lbl.modulate.a = 1.0
		btn.modulate.a = 1.0
		details_toggle.modulate.a = 1.0

## Ink on the slip: income is money brown-gold, the closing balances too, and only
## the shark's own cut is rust. Gulls and Gus settle in plain ink with a minus.
func _ink(label_text: String, prefix: String) -> Color:
	if label_text == "The shark's cut" or label_text == "Final payment":
		return UiKit.RUST
	if prefix == "+":
		return UiKit.MONEY_INK
	if label_text == "Left to spend at dawn" or label_text == "Closing balance":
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
	_stamp_ctrl.modulate.a = 0.55
	if _stamp_animated:
		UiKit.thump(_stamp_ctrl, STAMP_ANGLE)
		_stamp_ctrl.create_tween().tween_property(_stamp_ctrl, "modulate:a", 0.55, 0.2).set_delay(0.2)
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
