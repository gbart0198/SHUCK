extends Control
class_name DawnScreen
## Dawn: the only time you can spend. Boathouse on the first morning of every attempt,
## IOU clipboard plus crew placement on later dawns. The HUD is hidden while this is up.

signal start_day
signal walk

const TABS := [["beaches", "Crew", UiKit.GREEN]]
const CARD_W := 238.0
const GOOD_INK := Color("35603f")
const SHARK_NOTES := ["Tick tock, shucker.", "Don't make me come down there.", "Interest never sleeps.", "Nice knees. Shame if...", "I can smell the oysters from here.", "Pay up and nobody gets hurt.", "Big day. Don't blow it."]

var tab := "beaches"
var refreshers: Array[Callable] = []
var tab_buttons: Dictionary = {}
var grid: Container
var coast_grid: GridContainer
var heading: Label
var blurb: Label
var day_lbl: Label
var due_lbl: Label
var bank_lbl: Label
var loan_lbl: Label
var loan_bar: UiKit.Bar
var trouble: VBoxContainer
var go_b: Button
var pay_half: Button
var pay_all: Button
var plan_lbl: Label
var order_lbl: Label
var run_lbl: Label
var scrip_lbl: Label
var RetireRun: Button
var ConfirmRetire: Button
var CancelRetire: Button
var _retire_box: HBoxContainer
var _boat := false
var boat_run: Label
var boat_scrip: Label
var boat_pearls: Label
var boat_cash: Label
var shown_bank := -1.0
var refresh_t := 0.0
var _zones := -1
var _crew_sig := ""
var pay_root: Control
var details_root: Control
var coast_root: Control
var day_details_b: Button
var earned_lbl: Label
var extra_tag: Label
var extra_lbl: Label
var owed_gauge: UiKit.Bar
var detail_pills: HBoxContainer
var loan_paid_lbl: Label
var charter_pill: PanelContainer
var order_tip_lbl: Label
var coast_totals: Label
var record_strip: PanelContainer
var record_lbl: Label
var retire_row: HBoxContainer
var _pill_sig := ""

func show_pay() -> void:
	if pay_root != null:
		pay_root.visible = true
	if details_root != null:
		details_root.visible = false
	if coast_root != null:
		coast_root.visible = false

func show_details() -> void:
	if details_root != null:
		details_root.visible = true
	if pay_root != null:
		pay_root.visible = false
	if coast_root != null:
		coast_root.visible = false

func show_coast() -> void:
	if coast_root != null:
		coast_root.visible = true
	if pay_root != null:
		pay_root.visible = false
	if details_root != null:
		details_root.visible = false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.025, 0.035, 0.34)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	if Game.empire.at_boathouse():
		_boat = true
		set_process(false)
		_boathouse()
		_refresh_boat()
		return
	var root := UiKit.hbox(0)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	pay_root = _build_pay_sheet()
	pay_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(pay_root)
	details_root = _build_details()
	details_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(details_root)
	coast_root = _build_shop()
	coast_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coast_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(coast_root)
	Game.changed.connect(_on_changed)
	_rebuild_coast()
	_refresh()
	show_pay()

func _boathouse() -> void:
	var root := UiKit.hbox(22)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 26
	root.offset_top = 18
	root.offset_right = -26
	root.offset_bottom = -22
	add_child(root)
	root.add_child(_build_boat_sheet())
	var board := UiKit.panel()
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(board)
	var inner := UiKit.vbox(4)
	board.add_child(inner)
	heading = UiKit.title("Fly one flag", UiKit.L, UiKit.CREAM)
	inner.add_child(heading)
	blurb = UiKit.label("One charter for the whole run. Free.", UiKit.S, UiKit.SAND)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(blurb)
	record_strip = UiKit.kraft(10)
	record_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	record_lbl = UiKit.label("", UiKit.S, UiKit.INK)
	record_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	record_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	record_strip.add_child(record_lbl)
	inner.add_child(record_strip)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		pad.add_theme_constant_override(side, 12)
	scroll.add_child(pad)
	var content := UiKit.vbox(18)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_child(content)
	grid = HFlowContainer.new()
	var flow := grid as HFlowContainer
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	flow.alignment = FlowContainer.ALIGNMENT_CENTER
	flow.add_theme_constant_override("h_separation", 22)
	flow.add_theme_constant_override("v_separation", 26)
	content.add_child(flow)
	for ch in Catalog.CHARTERS:
		_charter_card(str(ch.get("id", "")), str(ch.get("name", "")), str(ch.get("desc", "")))
	content.add_child(UiKit.spacer(0, 16))
	var keep := UiKit.label("Gear, training, the lab, shells, pets, pearls and scrip stay. Cash, crew and beaches reset.", UiKit.XS, UiKit.SAND)
	keep.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(keep)
	var load_body := UiKit.vbox(4)
	load_body.visible = false
	var chips := UiKit.hbox(8)
	inner.add_child(chips)
	var load_b := UiKit.button("Packed for this run", func() -> void: load_body.visible = not load_body.visible, UiKit.S, UiKit.BTN)
	load_b.custom_minimum_size = Vector2(0, 36)
	load_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.add_child(load_b)
	var stalls := UiKit.button("Walk the stalls", func() -> void: walk.emit(), UiKit.S, UiKit.BTN)
	stalls.custom_minimum_size = Vector2(0, 36)
	stalls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chips.add_child(stalls)
	go_b = UiKit.button("", func() -> void: start_day.emit(), UiKit.M, UiKit.GREEN)
	go_b.custom_minimum_size = Vector2(0, 54)
	inner.add_child(go_b)
	inner.add_child(load_body)
	_build_loadout(load_body)
	Game.changed.connect(_on_changed)

func _build_boat_sheet() -> Control:
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", UiKit.box("clipboard", Vector4(26, 26, 26, 26), Vector4(16, 26, 18, 20)))
	board.custom_minimum_size = Vector2(392, 0)
	var stack := UiKit.vbox(-26)
	board.add_child(stack)
	var clip := TextureRect.new()
	clip.texture = load("res://art/ui/clip.svg")
	clip.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	clip.custom_minimum_size = Vector2(0, 40)
	clip.z_index = 2
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(clip)
	var sheet := UiKit.paper(22)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(sheet)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sheet.add_child(scroll)
	var v := UiKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(v)
	v.add_child(UiKit.spacer(0, 8))
	v.add_child(UiKit.title("BOATHOUSE", UiKit.L, UiKit.INK))
	boat_run = UiKit.tag("", UiKit.INK_SOFT)
	v.add_child(boat_run)
	v.add_child(UiKit.rule(Color(UiKit.INK, 0.3)))
	var head := UiKit.hbox(12)
	v.add_child(head)
	var face := UiKit.creditor(96)
	face.custom_minimum_size = Vector2(104, 96)
	head.add_child(face)
	var hv := UiKit.vbox(2)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hv)
	hv.add_child(UiKit.title("I.O.U.", UiKit.L, UiKit.INK))
	hv.add_child(UiKit.tag("ONE TRILLION DOLLARS", UiKit.INK_SOFT))
	hv.add_child(UiKit.tag("PAYABLE NIGHTLY", UiKit.RUST))
	var terms_due := UiKit.title("", UiKit.M, UiKit.RUST)
	terms_due.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(terms_due)
	var terms_rule := UiKit.label("", UiKit.XS, UiKit.INK_SOFT)
	terms_rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(terms_rule)
	refreshers.append(func() -> void:
		var em := Game.empire
		terms_due.text = "Tonight he takes %s" % Num.cash(em.debt_due())
		terms_rule.text = "Then the daily minimum, or %d%% of your best day's take — whichever is higher." % int(roundf(Catalog.SHARK_SHARE * 100.0)))
	boat_scrip = _stat_box(v, "Harbor scrip", UiKit.INK)
	boat_pearls = _stat_box(v, "Pearls", UiKit.INK)
	boat_cash = _stat_box(v, "Cash", UiKit.MONEY_INK)
	var earn := UiKit.label("One sale earns %d scrip, even on a loss." % Catalog.SALE_SCRIP, UiKit.XS, UiKit.INK_SOFT)
	earn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(earn)
	var first := UiKit.label("Rake the flats, shuck at a bench, sell at the dock.", UiKit.XS, UiKit.INK_SOFT)
	first.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(first)
	return board

func _charter_card(cid: String, cname: String, desc: String) -> void:
	var tall := 340.0 if Game.empire.runs <= 1 else 260.0
	var c := _card(cname, UiKit.GOLD, tall, "", 300.0)
	var perk := "Free · whole run"
	match cid:
		"oyster":
			perk = "+35% per sale"
			desc = "For oysters you shuck yourself. Crew crates sell at the usual rate."
		"union":
			perk = "20% off hires"
			desc = "A better deal at the Hiring Hall, even on robots."
		"dry":
			perk = "Free fixes"
			desc = "The harbor picks up the tab for strikes and rust repairs."
	c.big.text = perk
	var ring := PanelContainer.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.add_theme_stylebox_override("panel", UiKit.style(Color.TRANSPARENT, UiKit.SEA_GLASS, 10, 2))
	(c.card as Control).add_child(ring)
	ring.visible = false
	var sign := UiKit.button("", func() -> void: Game.choose_charter(cid), UiKit.S, UiKit.BTN_GOOD)
	sign.custom_minimum_size = Vector2(0, 44)
	(c.foot as VBoxContainer).add_child(sign)
	var signed := UiKit.pill("Signed on", UiKit.INK, UiKit.SEA_GLASS, UiKit.S)
	(signed.get_node("Text") as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	(c.foot as VBoxContainer).add_child(signed)
	signed.visible = false
	c.line.text = desc
	c.line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	refreshers.append(func() -> void:
		var on: bool = Game.empire.charter == cid
		sign.text = "Sign on"
		sign.visible = not on
		signed.visible = on
		ring.visible = on)

func _gear_art(icon: String) -> TextureRect:
	var art := TextureRect.new()
	art.texture = load("res://art/gear/%s.svg" % icon)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = Vector2(48, 42)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return art

func _loadout_cell(row: HBoxContainer, art: Control, caption: String) -> Label:
	var cell := UiKit.vbox(0)
	cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(cell)
	art.modulate = Color(0.78, 0.73, 0.65)
	art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cell.add_child(art)
	var cap := UiKit.tag(caption, UiKit.INK_SOFT)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(cap)
	var val := UiKit.title("", UiKit.M, UiKit.INK)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cell.add_child(val)
	return val

func _build_loadout(parent: VBoxContainer) -> void:
	var pack := UiKit.kraft(12)
	pack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(pack)
	var pv := UiKit.vbox(4)
	pack.add_child(pv)
	pv.add_child(UiKit.spacer(0, 2))
	var row := UiKit.hbox(10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_child(row)
	var rake_v := _loadout_cell(row, _gear_art("rake"), "Rake")
	var knife_v := _loadout_cell(row, _gear_art("knife"), "Knife")
	var bucket_v := _loadout_cell(row, _gear_art("bucket"), "Bucket")
	var sales_v := _loadout_cell(row, _gear_art("quality"), "Hand sales")
	var crew_art := UiKit.icon("crew", 42.0)
	crew_art.custom_minimum_size = Vector2(48, 42)
	var crew_v := _loadout_cell(row, crew_art, "Crew")
	refreshers.append(func() -> void:
		var em := Game.empire
		rake_v.text = "%s dmg" % Num.short(Catalog.rake_damage(em.level("rake")))
		knife_v.text = "%s dmg" % Num.short(Catalog.knife_damage(em.level("knife")))
		bucket_v.text = "%d oysters" % Catalog.bucket_capacity(em.level("bucket"))
		sales_v.text = "×%.2f" % em.hand_mult()
		var tr := 0
		for cd in Catalog.CREW:
			tr += em.train_level(str(cd.id))
		if tr > 0:
			var courses := "1 course" if tr == 1 else "%d courses" % tr
			crew_v.text = "Lab · " + courses if em.lab else courses
		else:
			crew_v.text = "Lab ready" if em.lab else "—")

func _refresh_boat() -> void:
	var e := Game.empire
	var best: int = e.best_day
	boat_run.text = ("Run %d" % e.runs) + ((" · Best day %d" % best) if best > 0 else " · First tide")
	boat_scrip.text = "%d" % e.scrip
	boat_pearls.text = "%d" % e.pearls
	boat_cash.text = Num.cash(e.cash)
	go_b.text = "Start run %d" % e.runs
	var returning: bool = e.runs > 1 or best > 0
	record_strip.visible = returning
	if returning:
		record_lbl.text = ("Best day %d · Run %d" % [best, e.runs]) if best > 0 else ("Run %d · no records yet" % e.runs)
	for r in refreshers:
		r.call()

func _build_pay_sheet() -> Control:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", UiKit.box("clipboard", Vector4(26, 26, 26, 26), Vector4(16, 26, 18, 20)))
	board.custom_minimum_size = Vector2(460, 0)
	center.add_child(board)
	var stack := UiKit.vbox(-26)
	board.add_child(stack)
	var clip := TextureRect.new()
	clip.texture = load("res://art/ui/clip.svg")
	clip.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	clip.custom_minimum_size = Vector2(0, 40)
	clip.z_index = 2
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(clip)
	var sheet := UiKit.paper(22)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(sheet)
	var v := UiKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.add_child(v)
	var head := UiKit.hbox(8)
	v.add_child(head)
	head.add_child(UiKit.title("I.O.U.", UiKit.M, UiKit.INK))
	head.add_child(UiKit.spacer())
	day_lbl = UiKit.title("", UiKit.M, UiKit.INK)
	day_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(day_lbl)
	run_lbl = UiKit.tag("", Color("5e5445"))
	v.add_child(run_lbl)
	v.add_child(UiKit.rule(Color(UiKit.INK, 0.3)))
	v.add_child(UiKit.tag("OWED TONIGHT", UiKit.INK_SOFT))
	due_lbl = UiKit.title("", UiKit.M, UiKit.RUST)
	due_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(due_lbl)
	var status := UiKit.hbox(10)
	v.add_child(status)
	var earned_box := UiKit.vbox(0)
	earned_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(earned_box)
	earned_box.add_child(UiKit.tag("EARNED TODAY", UiKit.INK_SOFT))
	earned_lbl = UiKit.title("", UiKit.M, UiKit.MONEY_INK)
	earned_box.add_child(earned_lbl)
	var extra_box := UiKit.vbox(0)
	extra_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_child(extra_box)
	extra_tag = UiKit.tag("", UiKit.INK_SOFT)
	extra_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	extra_box.add_child(extra_tag)
	extra_lbl = UiKit.title("", UiKit.M, UiKit.RUST)
	extra_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	extra_box.add_child(extra_lbl)
	owed_gauge = UiKit.gauge(UiKit.MONEY_INK, 6.0)
	v.add_child(owed_gauge)
	plan_lbl = UiKit.label("", UiKit.S, UiKit.INK)
	plan_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(plan_lbl)
	go_b = UiKit.button("", func() -> void: start_day.emit(), UiKit.M, UiKit.GREEN)
	go_b.custom_minimum_size = Vector2(0, 68)
	v.add_child(go_b)
	var details_row := UiKit.hbox(8)
	v.add_child(details_row)
	day_details_b = UiKit.button("Day details", func() -> void: show_details(), UiKit.S, UiKit.BTN)
	day_details_b.name = "DayDetails"
	day_details_b.custom_minimum_size = Vector2(0, 40)
	day_details_b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details_row.add_child(day_details_b)
	detail_pills = UiKit.hbox(6)
	detail_pills.alignment = BoxContainer.ALIGNMENT_END
	detail_pills.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	details_row.add_child(detail_pills)
	var coast_b := UiKit.button("Manage coast", func() -> void: show_coast(), UiKit.S, UiKit.BTN)
	coast_b.custom_minimum_size = Vector2(0, 40)
	v.add_child(coast_b)
	var stalls := UiKit.button("Walk the stalls", func() -> void: walk.emit(), UiKit.S, UiKit.BTN)
	stalls.custom_minimum_size = Vector2(0, 34)
	stalls.modulate = Color(1.0, 1.0, 1.0, 0.85)
	v.add_child(stalls)
	v.add_child(UiKit.rule(Color(UiKit.INK, 0.25)))
	retire_row = UiKit.hbox(8)
	retire_row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(retire_row)
	RetireRun = UiKit.button("Retire run", _ask_retire, UiKit.S, UiKit.BTN)
	RetireRun.name = "RetireRun"
	RetireRun.custom_minimum_size = Vector2(150, 32)
	UiKit.paint_danger(RetireRun, false, true)
	retire_row.add_child(RetireRun)
	_retire_box = UiKit.hbox(0)
	v.add_child(_retire_box)
	var rust_edge := ColorRect.new()
	rust_edge.color = UiKit.RUST
	rust_edge.custom_minimum_size = Vector2(4, 0)
	rust_edge.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_retire_box.add_child(rust_edge)
	var rgap := Control.new()
	rgap.custom_minimum_size = Vector2(8, 0)
	rgap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_retire_box.add_child(rgap)
	var rcontent := UiKit.vbox(6)
	rcontent.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_retire_box.add_child(rcontent)
	rcontent.add_child(UiKit.title("End this run?", UiKit.S, UiKit.INK))
	rcontent.add_child(UiKit.label("You lose: run cash, crew and gates.", UiKit.S, UiKit.INK_SOFT))
	rcontent.add_child(UiKit.label("You keep: scrip, pearls and upgrades.", UiKit.S, UiKit.INK_SOFT))
	var confirm_row := UiKit.hbox(8)
	confirm_row.alignment = BoxContainer.ALIGNMENT_END
	rcontent.add_child(confirm_row)
	CancelRetire = UiKit.button("Keep fishing", _cancel_retire, UiKit.S, UiKit.BTN)
	CancelRetire.name = "CancelRetire"
	CancelRetire.custom_minimum_size = Vector2(150, 34)
	confirm_row.add_child(CancelRetire)
	ConfirmRetire = UiKit.button("Confirm retire", _confirm_retire, UiKit.S, UiKit.RED)
	ConfirmRetire.name = "ConfirmRetire"
	ConfirmRetire.custom_minimum_size = Vector2(150, 34)
	confirm_row.add_child(ConfirmRetire)
	_retire_box.visible = false
	return center

func _build_details() -> Control:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", UiKit.box("clipboard", Vector4(26, 26, 26, 26), Vector4(16, 26, 18, 20)))
	board.custom_minimum_size = Vector2(700, 0)
	center.add_child(board)
	var stack := UiKit.vbox(-26)
	board.add_child(stack)
	var clip := TextureRect.new()
	clip.texture = load("res://art/ui/clip.svg")
	clip.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	clip.custom_minimum_size = Vector2(0, 40)
	clip.z_index = 2
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(clip)
	var sheet := UiKit.paper(22)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(sheet)
	var v := UiKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.add_child(v)
	var nav := UiKit.hbox(8)
	v.add_child(nav)
	var back_b := UiKit.button("Back", func() -> void: show_pay(), UiKit.S, UiKit.BTN)
	back_b.custom_minimum_size = Vector2(110, 34)
	nav.add_child(back_b)
	nav.add_child(UiKit.spacer())
	nav.add_child(UiKit.title("Day details", UiKit.M, UiKit.INK))
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(0, 440)
	wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(wrap)
	var dscroll := ScrollContainer.new()
	dscroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	wrap.add_child(dscroll)
	var dv := UiKit.vbox(8)
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.add_child(dv)
	dv.add_child(UiKit.tag("STILL OWED IN TOTAL", UiKit.INK_SOFT))
	loan_lbl = UiKit.title("", UiKit.M, UiKit.RUST)
	loan_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(loan_lbl)
	var loan_row := UiKit.hbox(8)
	dv.add_child(loan_row)
	loan_bar = UiKit.gauge(UiKit.SEA_DEEP, 6)
	loan_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	loan_row.add_child(loan_bar)
	loan_paid_lbl = UiKit.tag("", UiKit.INK_SOFT)
	loan_paid_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	loan_row.add_child(loan_paid_lbl)
	var note := UiKit.label(SHARK_NOTES[Game.empire.day % SHARK_NOTES.size()] + "   — S.", UiKit.S, UiKit.RUST)
	note.rotation = deg_to_rad(-2.5)
	note.modulate = Color(1, 1, 1, 0.8)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(note)
	var pay := UiKit.hbox(6)
	dv.add_child(pay)
	pay_half = UiKit.button("Pay half", func() -> void: Game.pay_loan(floor(_surplus() * 0.5)), UiKit.S, UiKit.BTN)
	UiKit.paint_primary(pay_half)
	pay_half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay.add_child(pay_half)
	pay_all = UiKit.button("Pay all", func() -> void: Game.pay_loan(Game.empire.loan_left if Game.empire.cash >= Game.empire.loan_left else _surplus()), UiKit.S, UiKit.BTN)
	pay_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay.add_child(pay_all)
	bank_lbl = _stat_box(dv, "In your bank", UiKit.MONEY_INK)
	scrip_lbl = _stat_box(dv, "Harbor scrip", UiKit.INK)
	var charter_row := UiKit.hbox(8)
	dv.add_child(charter_row)
	charter_row.add_child(UiKit.tag("CHARTER", UiKit.INK_SOFT))
	charter_pill = UiKit.pill("", UiKit.INK, UiKit.CHIP, UiKit.S)
	charter_row.add_child(charter_pill)
	dv.add_child(UiKit.tag("TROUBLE", UiKit.INK_SOFT))
	trouble = UiKit.vbox(6)
	trouble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_child(trouble)
	dv.add_child(UiKit.spacer(0, 28))
	var shade := UiKit.fade(UiKit.PAPER)
	UiKit.anchor(shade, Control.PRESET_BOTTOM_WIDE, Vector2(0, -28))
	wrap.add_child(shade)
	var ticket := UiKit.kraft(14)
	v.add_child(ticket)
	var tv := UiKit.hbox(8)
	ticket.add_child(tv)
	var tleft := UiKit.vbox(0)
	tleft.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(tleft)
	tleft.add_child(UiKit.tag("KITCHEN ORDER", UiKit.INK_SOFT))
	order_lbl = UiKit.label("", UiKit.S, UiKit.INK)
	order_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tleft.add_child(order_lbl)
	order_tip_lbl = UiKit.title("", UiKit.M, UiKit.MONEY_INK)
	order_tip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	order_tip_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_child(order_tip_lbl)
	return center

func _surplus() -> float:
	return maxf(0.0, Game.empire.cash - Game.empire.debt_due())

func _stat_box(parent: VBoxContainer, caption: String, color: Color) -> Label:
	var row := UiKit.hbox(6)
	parent.add_child(row)
	var c := UiKit.tag(caption, UiKit.INK)
	c.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(c)
	var dots := UiKit.label("", UiKit.XS, Color(UiKit.INK, 0.35))
	dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dots.clip_text = true
	dots.text = " . . . . . . . . . . . . . . . . . . . . . . . ."
	dots.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(dots)
	var amount := UiKit.title("", UiKit.M, color)
	amount.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(amount)
	return amount

func _sentence(s: String) -> String:
	var t := s.strip_edges().to_lower()
	if t.is_empty():
		return s
	return t.substr(0, 1).to_upper() + t.substr(1)

func _fill_trouble() -> void:
	for c in trouble.get_children():
		trouble.remove_child(c)
		c.queue_free()
	var e := Game.empire
	if e.hazards.is_empty():
		trouble.add_child(UiKit.label("Calm seas today.", UiKit.S, UiKit.INK_SOFT))
		return
	for i in e.hazards.size():
		var idx := i
		var h: Dictionary = e.hazards[i]
		if i > 0:
			trouble.add_child(UiKit.rule(Color(UiKit.INK, 0.18)))
		var d := Catalog.hazard(str(h.id))
		var paid: bool = bool(h.get("paid", false))
		var tv := UiKit.vbox(2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trouble.add_child(tv)
		var top := UiKit.hbox(6)
		tv.add_child(top)
		var n := UiKit.title(_sentence(str(d.name)), UiKit.S, UiKit.INK)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if paid:
			n.modulate = Color(1, 1, 1, 0.55)
		top.add_child(n)
		if paid:
			var done := UiKit.pill("Sorted", UiKit.CREAM, UiKit.SEA_DEEP, UiKit.XS)
			done.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(done)
		elif e.hazard_payable(h):
			var b := UiKit.button("", func() -> void: Game.pay_hazard(idx), UiKit.S, UiKit.BTN)
			b.custom_minimum_size = Vector2(150, 34)
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(b)
			refreshers.append(func() -> void:
				var em := Game.empire
				if idx >= em.hazards.size():
					return
				var hh: Dictionary = em.hazards[idx]
				if bool(hh.get("paid", false)):
					return
				var c := em.hazard_fix_cost(hh)
				var kind := "Pizza" if str(hh.id) == "strike" else "Repair"
				if c <= 0.0:
					b.text = "%s: free" % kind
					b.disabled = false
				else:
					b.text = "%s %s" % [kind, Num.cash(c)]
					b.disabled = em.cash < c)
		var txt := UiKit.label(e.hazard_text(h), UiKit.S, UiKit.INK_SOFT)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.custom_minimum_size = Vector2(200, 0)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if paid:
			txt.modulate = Color(1, 1, 1, 0.75)
		tv.add_child(txt)

func _build_shop() -> Control:
	var v := UiKit.vbox(-6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UiKit.hbox(4)
	top.add_child(UiKit.spacer(18, 0))
	top.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(top)
	for t in TABS:
		var id := str(t[0])
		var b := UiKit.button(str(t[1]), func() -> void: show_tab(id), UiKit.S, t[2])
		b.custom_minimum_size = Vector2(118, 46)
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		top.add_child(b)
		tab_buttons[id] = [b, t[2]]
	top.visible = TABS.size() > 1
	var p := UiKit.panel()
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(p)
	var inner := UiKit.vbox(4)
	p.add_child(inner)
	var nav := UiKit.hbox(8)
	inner.add_child(nav)
	var back_b := UiKit.button("Back", func() -> void: show_pay(), UiKit.S, UiKit.BTN)
	back_b.custom_minimum_size = Vector2(110, 34)
	nav.add_child(back_b)
	nav.add_child(UiKit.spacer())
	var head_row := UiKit.hbox(8)
	inner.add_child(head_row)
	heading = UiKit.title("", UiKit.M, UiKit.CREAM)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(heading)
	coast_totals = UiKit.tag("", UiKit.SAND)
	coast_totals.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head_row.add_child(coast_totals)
	blurb = UiKit.label("", UiKit.S, Color("cfd6ca"))
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(blurb)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		pad.add_theme_constant_override(side, 12)
	scroll.add_child(pad)
	grid = GridContainer.new()
	coast_grid = grid as GridContainer
	coast_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	coast_grid.columns = 3
	coast_grid.add_theme_constant_override("h_separation", 22)
	coast_grid.add_theme_constant_override("v_separation", 26)
	pad.add_child(coast_grid)
	return v

func _ask_retire() -> void:
	if _retire_box != null:
		_retire_box.visible = true
	if RetireRun != null:
		RetireRun.disabled = true
		RetireRun.mouse_filter = Control.MOUSE_FILTER_IGNORE
		RetireRun.modulate = Color(1, 1, 1, 0.0)

func _cancel_retire() -> void:
	if _retire_box != null:
		_retire_box.visible = false
	if RetireRun != null:
		RetireRun.disabled = false
		RetireRun.mouse_filter = Control.MOUSE_FILTER_STOP
		RetireRun.modulate = Color(1, 1, 1, 1.0)

func _confirm_retire() -> void:
	Game.retire_run()

func show_tab(id: String) -> void:
	if grid == null:
		return
	if _boat:
		_refresh_boat()
		return
	tab = id
	_rebuild_coast()
	show_coast()

func _rebuild_coast() -> void:
	if coast_grid == null:
		return
	for k in tab_buttons.keys():
		var tb: Button = tab_buttons[k][0]
		UiKit.tab_style(tb, k == tab)
	heading.text = "Crew on the coast"
	blurb.text = "Crew work the best beach unless placed.\nSet them with − and + before you launch."
	refreshers.clear()
	refreshers.append(func() -> void:
		var em := Game.empire
		var asg := em.assignment()
		var owned_n := 0
		var placed := 0
		for cd in Catalog.CREW:
			var cid := str(cd.id)
			owned_n += em.owned(cid)
			var per: Array = asg[cid]
			for z in em.zones_unlocked:
				placed += int(per[z])
		coast_totals.text = "Placed %d / %d · idle %d" % [placed, owned_n, maxi(0, owned_n - placed)])
	for c in coast_grid.get_children():
		coast_grid.remove_child(c)
		c.queue_free()
	_fill_trouble()
	var e := Game.empire
	_zones = e.zones_unlocked
	_crew_sig = _sig(e)
	if tab == "beaches":
		_beaches()

func _process(dt: float) -> void:
	if _boat:
		return
	refresh_t -= dt
	if refresh_t <= 0.0:
		refresh_t = 0.25
		_refresh()
	var e := Game.empire
	shown_bank = e.cash if shown_bank < 0.0 else lerpf(shown_bank, e.cash, clampf(dt * 10.0, 0.0, 1.0))
	if absf(shown_bank - e.cash) < 0.5:
		shown_bank = e.cash
	bank_lbl.text = Num.cash(shown_bank)

func _on_changed() -> void:
	if _boat:
		_refresh_boat()
		return
	var e := Game.empire
	if e.zones_unlocked != _zones or _sig(e) != _crew_sig:
		_rebuild_coast()
	_refresh()

func _sig(e: Empire) -> String:
	var parts: Array[String] = []
	for c in Catalog.CREW:
		parts.append(str(e.owned(str(c.id)) > 0))
	return ",".join(parts) + str(e.zones_unlocked) + str(e.hazards.size()) + str(e.alloc.is_empty())

func _refresh_detail_pills(e: Empire) -> void:
	if detail_pills == null:
		return
	var ids: Array[String] = []
	for h in e.hazards:
		ids.append(str((h as Dictionary).get("id", "")))
	var sig := "%d|%s|%s" % [e.hazards.size(), e.cash >= e.loan_left, ";".join(ids)]
	if sig == _pill_sig:
		return
	_pill_sig = sig
	for c in detail_pills.get_children():
		detail_pills.remove_child(c)
		c.queue_free()
	if not e.hazards.is_empty():
		var hn := e.hazards.size()
		detail_pills.add_child(UiKit.pill("%d hazard" % hn if hn == 1 else "%d hazards" % hn))
		for h in e.hazards:
			var d := Catalog.hazard(str((h as Dictionary).id))
			detail_pills.add_child(UiKit.pill(_sentence(str(d.name))))
	if e.cash >= e.loan_left:
		detail_pills.add_child(UiKit.pill("Loan payoff"))

func _refresh() -> void:
	if _boat:
		_refresh_boat()
		return
	var e := Game.empire
	day_lbl.text = "Day %d" % e.day
	run_lbl.text = ("Run %d" % e.runs) + ((" · Best day %d" % e.best_day) if e.best_day > 0 else " · First tide")
	var due := e.debt_due()
	var short := e.debt_short()
	var earned := due - short
	due_lbl.text = Num.cash(due)
	earned_lbl.text = Num.cash(earned)
	if short > 0.0:
		extra_tag.text = "STILL SHORT"
		extra_lbl.text = Num.cash(short)
		extra_lbl.add_theme_color_override("font_color", UiKit.RUST)
		plan_lbl.text = "Earn it before sundown. Anything extra pays the loan."
	else:
		extra_tag.text = "TO SPARE"
		extra_lbl.text = Num.cash(_surplus())
		extra_lbl.add_theme_color_override("font_color", UiKit.MONEY_INK)
		plan_lbl.text = "Covered for tonight. Anything extra pays the loan."
	owed_gauge.set_value(clampf(earned / maxf(due, 1.0), 0.0, 1.0))
	scrip_lbl.text = "%d" % e.scrip
	var ch: Dictionary = Catalog.charter(e.charter)
	UiKit.set_chip(charter_pill, str(ch.get("name", "Oyster bar")) if not ch.is_empty() else "Oyster bar")
	var paid := Catalog.LOAN_TOTAL - e.loan_left
	order_lbl.text = "%d hand-shucked meat" % Catalog.ORDER_SIZE
	order_tip_lbl.text = Num.cash(e.order_tip())
	loan_lbl.text = Num.cash(e.loan_left)
	loan_bar.set_value(clampf(paid / Catalog.LOAN_TOTAL, 0.0, 1.0))
	loan_paid_lbl.text = "Paid %d%%" % int(roundf(100.0 * paid / Catalog.LOAN_TOTAL))
	pay_half.get_parent().visible = e.cash >= e.loan_left or _surplus() > 0.0
	pay_half.disabled = _surplus() < 2.0
	pay_all.disabled = _surplus() < 1.0 and e.cash < e.loan_left
	pay_all.text = "Clear the loan" if e.cash >= e.loan_left else "Pay all"
	due_lbl.tooltip_text = "The daily minimum, or %d%% of your best day's take — whichever is higher. A wedding adds 35%%." % int(roundf(Catalog.SHARK_SHARE * 100.0))
	go_b.text = "Start day %d" % e.day
	_refresh_detail_pills(e)
	for r in refreshers:
		r.call()

func _card(title: String, _color: Color, height := 230.0, stamp := "", width := CARD_W) -> Dictionary:
	var card := PanelContainer.new()
	var illustrated := stamp != ""
	card.custom_minimum_size = Vector2(width, 290 if illustrated else height)
	card.add_theme_stylebox_override("panel", UiKit.kraft_box(18))
	card.rotation = deg_to_rad([-1.2, 0.8, -0.4, 1.3, -0.9][grid.get_child_count() % 5])
	grid.add_child(card)
	var v := UiKit.vbox(2)
	card.add_child(v)
	var hole := TagHole.new()
	hole.custom_minimum_size = Vector2(0, 16)
	v.add_child(hole)
	var nm := UiKit.title(title, UiKit.M, UiKit.INK)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var big := UiKit.tag("", UiKit.INK_SOFT) if illustrated else UiKit.title("", UiKit.M, UiKit.INK)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	big.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if illustrated:
		var art := TextureRect.new()
		art.texture = load("res://art/gear/%s.svg" % stamp)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size.y = 74
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(art)
		v.add_child(nm)
		v.add_child(big)
	else:
		v.add_child(nm)
		v.add_child(big)
	var line := UiKit.label("", UiKit.S, UiKit.INK_SOFT)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(line)
	var foot := UiKit.vbox(5)
	v.add_child(foot)
	card.mouse_entered.connect(func() -> void: _hover(card, true))
	card.mouse_exited.connect(func() -> void: _hover(card, false))
	card.resized.connect(func() -> void: card.pivot_offset = Vector2(card.size.x * 0.5, 0))
	return {"card": card, "name": nm, "big": big, "line": line, "foot": foot}

func _hover(card: Control, on: bool) -> void:
	var rest: float = card.get_meta("rest", card.rotation)
	card.set_meta("rest", rest)
	var tw := card.create_tween()
	if on:
		tw.tween_property(card, "rotation", rest + deg_to_rad(3.0), 0.09)
		tw.tween_property(card, "rotation", rest - deg_to_rad(1.5), 0.12)
	tw.tween_property(card, "rotation", rest, 0.15)

func _pop(card: Control) -> void:
	var tw := card.create_tween()
	tw.tween_property(card, "position:y", card.position.y + 6.0, 0.05)
	tw.tween_property(card, "position:y", card.position.y, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var s := UiKit.stamp("SOLD", UiKit.RUST, UiKit.L)
	add_child(s)
	s.reset_size()
	s.global_position = card.global_position + card.size * 0.5 - s.size * 0.5
	UiKit.thump(s, -9.0)
	Sfx.play("stamp", -6.0, randf_range(0.9, 1.05))
	var fade := s.create_tween()
	fade.tween_interval(0.55)
	fade.tween_property(s, "modulate:a", 0.0, 0.25)
	fade.tween_callback(s.queue_free)

func _buy_card(title: String, color: Color, buy: Callable, stamp := "") -> Dictionary:
	var c := _card(title, color, 230.0, stamp)
	var tag := UiKit.button("", func() -> void: _try(c.card, buy), UiKit.S, UiKit.BTN_GOOD)
	tag.add_theme_color_override("font_color", UiKit.GOLD)
	tag.add_theme_color_override("font_hover_color", UiKit.GOLD)
	tag.custom_minimum_size = Vector2(0, 46)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(c.foot as VBoxContainer).add_child(tag)
	(c.card as Control).gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not tag.disabled:
			_try(c.card, buy))
	c["tag"] = tag
	return c

func _try(card: Control, buy: Callable) -> void:
	if bool(buy.call()) and is_instance_valid(card) and card.is_inside_tree():
		_pop(card)

func _price(c: Dictionary, cost: float, can: bool, text := "") -> void:
	var tag: Button = c.tag
	tag.text = text if text != "" else Num.cash(cost)
	tag.disabled = not can
	tag.tooltip_text = tag.text
	(c.card as Control).modulate = Color(1, 1, 1, 1.0) if can else Color(0.86, 0.84, 0.8, 1.0)

class TagHole extends Control:
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 7)
		draw_line(c, c + Vector2(0, -34), Color("d8c7a0"), 2.0, true)
		draw_circle(c, 6.5, Color("8d6a40"))
		draw_circle(c, 4.2, Color("2b2118"))

func _coast_card_h() -> float:
	return 150.0 + 34.0 * float(Catalog.CREW.size())

func _beaches() -> void:
	var e := Game.empire
	if e.zones_unlocked < Catalog.ZONES.size():
		var nz := e.zones_unlocked
		var z := Catalog.zone(nz)
		var g := _buy_card(str(z.name), Color(0.45, 0.45, 0.42), func() -> bool: return Game.unlock_zone(nz))
		(g.card as Control).custom_minimum_size = Vector2(320, _coast_card_h())
		(g.big as Label).visible = false
		var lock := UiKit.stamp("Gate locked", UiKit.RUST, UiKit.S)
		(g.foot as VBoxContainer).add_child(lock)
		(g.foot as VBoxContainer).move_child(lock, 0)
		refreshers.append(func() -> void:
			var em := Game.empire
			g.line.text = "%s\n%s per meat" % [z.oyster, Num.cash(float(z.value))]
			_price(g, em.zone_cost(nz), em.cash >= em.zone_cost(nz), "Open   %s" % Num.cash(em.zone_cost(nz))))
	for zi in range(e.zones_unlocked - 1, -1, -1):
		_beach_card(zi)
	if not e.alloc.is_empty():
		var auto := UiKit.button("Auto-place everyone", func() -> void: Game.alloc_reset(), UiKit.S, UiKit.BTN)
		auto.custom_minimum_size = Vector2(320, 44)
		coast_grid.add_child(auto)

func _beach_card(zi: int) -> void:
	var z := Catalog.zone(zi)
	var e := Game.empire
	var owned: Array = []
	for cd in Catalog.CREW:
		if e.owned(str(cd.id)) > 0:
			owned.append(cd)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UiKit.kraft_box(18))
	card.custom_minimum_size = Vector2(320, _coast_card_h())
	coast_grid.add_child(card)
	var v := UiKit.vbox(2)
	card.add_child(v)
	var hole := TagHole.new()
	hole.custom_minimum_size = Vector2(0, 16)
	v.add_child(hole)
	v.add_child(UiKit.spacer(0, 6))
	var head := UiKit.hbox(8)
	v.add_child(head)
	var nm := UiKit.label(str(z.name), UiKit.S, UiKit.INK)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(nm)
	var val := UiKit.title("", UiKit.M, UiKit.INK)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(val)
	var sub := UiKit.hbox(8)
	v.add_child(sub)
	var per := UiKit.tag("per meat", UiKit.INK_SOFT)
	per.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	per.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.add_child(per)
	var flag := UiKit.pill("", UiKit.INK, UiKit.CHIP, UiKit.XS)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sub.add_child(flag)
	flag.visible = false
	v.add_child(UiKit.rule(Color(UiKit.INK, 0.18)))
	if owned.is_empty():
		var none := UiKit.label("No crew yet", UiKit.S, UiKit.INK_SOFT)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		none.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(none)
	else:
		for cd in owned:
			var id := str(cd.id)
			var row := UiKit.hbox(4)
			v.add_child(row)
			var who := UiKit.label(str(cd.name), UiKit.S, UiKit.INK)
			who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			who.autowrap_mode = TextServer.AUTOWRAP_OFF
			row.add_child(who)
			var minus := UiKit.button("-", func() -> void: Game.alloc_move(id, zi, -1), UiKit.S, UiKit.BTN_GOOD)
			minus.custom_minimum_size = Vector2(34, 30)
			row.add_child(minus)
			var n := UiKit.tag("", UiKit.INK, UiKit.S)
			n.custom_minimum_size = Vector2(64, 0)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(n)
			var plus := UiKit.button("+", func() -> void: Game.alloc_move(id, zi, 1), UiKit.S, UiKit.BTN_GOOD)
			plus.custom_minimum_size = Vector2(34, 30)
			row.add_child(plus)
			refreshers.append(func() -> void:
				var em := Game.empire
				var k := int(em.assignment()[id][zi])
				var cap := em.slots(zi, id)
				n.text = "%d / %d" % [k, cap]
				minus.disabled = k <= 0
				minus.modulate = Color(1, 1, 1, 0.35 if minus.disabled else 1.0)
				plus.disabled = k >= cap or k >= em.owned(id)
				plus.modulate = Color(1, 1, 1, 0.35 if plus.disabled else 1.0))
	refreshers.append(func() -> void:
		var em := Game.empire
		val.text = Num.cash(em.zone_value(zi))
		var f := ""
		if em.flooded(zi):
			f = "Flooded"
		else:
			var rt := em.hazard_of("redtide")
			if not rt.is_empty() and int(rt.zone) == zi:
				f = "Red tide"
		flag.visible = f != ""
		if f != "":
			(flag.get_node("Text") as Label).text = f)
