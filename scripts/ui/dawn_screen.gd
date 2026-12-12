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
var grid: HFlowContainer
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
var charter_lbl: Label
var scrip_lbl: Label
var RetireRun: Button
var ConfirmRetire: Button
var CancelRetire: Button
var _retire_box: VBoxContainer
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
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 26)
	content.add_child(grid)
	for ch in Catalog.CHARTERS:
		_charter_card(str(ch.get("id", "")), str(ch.get("name", "")), str(ch.get("desc", "")))
	var keep := UiKit.label("Gear, training, the lab, shells, pets, pearls and scrip stay. Cash, crew and beaches reset.", UiKit.XS, UiKit.SAND)
	keep.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(keep)
	var load_body := UiKit.vbox(4)
	load_body.visible = false
	var load_b := UiKit.button("Packed for this run", func() -> void: load_body.visible = not load_body.visible, UiKit.S, UiKit.BTN)
	load_b.custom_minimum_size = Vector2(0, 34)
	inner.add_child(load_b)
	inner.add_child(load_body)
	_build_loadout(load_body)
	var stalls := UiKit.button("Walk the stalls", func() -> void: walk.emit(), UiKit.S, UiKit.BTN)
	stalls.custom_minimum_size = Vector2(0, 40)
	inner.add_child(stalls)
	go_b = UiKit.button("", func() -> void: start_day.emit(), UiKit.M, UiKit.GREEN)
	go_b.custom_minimum_size = Vector2(0, 60)
	inner.add_child(go_b)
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
	var terms := UiKit.label("", UiKit.S, UiKit.RUST)
	terms.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	terms.custom_minimum_size = Vector2(300, 0)
	v.add_child(terms)
	refreshers.append(func() -> void:
		var em := Game.empire
		terms.text = "Tonight he takes %s by sundown. Then the daily minimum, or %d%% of your best day's take — whichever is higher." % [Num.cash(em.debt_due()), int(roundf(Catalog.SHARK_SHARE * 100.0))])
	boat_scrip = _stat_box(v, "Harbor scrip", UiKit.MONEY_INK)
	boat_pearls = _stat_box(v, "Pearls", UiKit.MONEY_INK)
	boat_cash = _stat_box(v, "Cash", UiKit.MONEY_INK)
	var earn := UiKit.label("One sale earns %d scrip, even on a loss." % Catalog.SALE_SCRIP, UiKit.XS, UiKit.INK_SOFT)
	earn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(earn)
	var first := UiKit.label("Rake the flats, shuck at a bench, sell at the dock.", UiKit.XS, UiKit.INK_SOFT)
	first.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(first)
	return board

func _charter_card(cid: String, cname: String, desc: String) -> void:
	var c := _card(cname, UiKit.GOLD, 260.0, "", 300.0)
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
	var sign := UiKit.button("", func() -> void: Game.choose_charter(cid), UiKit.S, UiKit.BTN_GOOD)
	sign.custom_minimum_size = Vector2(0, 44)
	(c.foot as VBoxContainer).add_child(sign)
	c.line.text = desc
	c.line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	refreshers.append(func() -> void:
		var active: String = Game.empire.charter
		if active == cid:
			sign.text = "Selected"
			sign.disabled = true
		else:
			sign.text = "Sign on"
			sign.disabled = false
		(c.card as Control).modulate = Color(1, 1, 1, 1.0 if active == cid else 0.92))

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
	pv.add_child(UiKit.tag("PACKED FOR THIS RUN", UiKit.INK_SOFT))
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
		bucket_v.text = "%d" % Catalog.bucket_capacity(em.level("bucket"))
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
	boat_run.text = ("ATTEMPT #%d" % e.runs) + (("   ·   BEST DAY %d" % best) if best > 0 else "   ·   FIRST TIDE")
	boat_scrip.text = "%d" % e.scrip
	boat_pearls.text = "%d" % e.pearls
	boat_cash.text = Num.cash(e.cash)
	go_b.text = "Start run %d" % e.runs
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
	head.add_child(UiKit.title("I.O.U.", UiKit.L, UiKit.INK))
	head.add_child(UiKit.spacer())
	day_lbl = UiKit.title("", UiKit.M, UiKit.INK)
	day_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(day_lbl)
	run_lbl = UiKit.tag("", UiKit.INK_SOFT)
	v.add_child(run_lbl)
	v.add_child(UiKit.rule(Color(UiKit.INK, 0.3)))
	v.add_child(UiKit.tag("OWED TONIGHT", UiKit.INK_SOFT))
	due_lbl = UiKit.title("", UiKit.L, UiKit.RUST)
	due_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(due_lbl)
	plan_lbl = UiKit.label("", UiKit.M, GOOD_INK)
	plan_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(plan_lbl)
	go_b = UiKit.button("", func() -> void: start_day.emit(), UiKit.M, UiKit.GREEN)
	go_b.custom_minimum_size = Vector2(0, 60)
	v.add_child(go_b)
	day_details_b = UiKit.button("Day details", func() -> void: show_details(), UiKit.S, UiKit.BTN)
	day_details_b.name = "DayDetails"
	day_details_b.custom_minimum_size = Vector2(0, 40)
	v.add_child(day_details_b)
	var coast_b := UiKit.button("Manage coast", func() -> void: show_coast(), UiKit.S, UiKit.BTN)
	coast_b.custom_minimum_size = Vector2(0, 40)
	v.add_child(coast_b)
	var stalls := UiKit.button("Walk the stalls", func() -> void: walk.emit(), UiKit.S, UiKit.BTN)
	stalls.custom_minimum_size = Vector2(0, 34)
	stalls.modulate = Color(1.0, 1.0, 1.0, 0.85)
	v.add_child(stalls)
	var retire_row := UiKit.hbox(8)
	retire_row.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(retire_row)
	RetireRun = UiKit.button("Retire run", _ask_retire, UiKit.S, UiKit.BTN)
	RetireRun.name = "RetireRun"
	RetireRun.custom_minimum_size = Vector2(130, 30)
	RetireRun.modulate = Color(1.0, 1.0, 1.0, 0.85)
	retire_row.add_child(RetireRun)
	_retire_box = UiKit.vbox(6)
	v.add_child(_retire_box)
	var warn := UiKit.label("Retire this run? You lose run cash, crew and gates. You keep scrip, pearls and upgrades.", UiKit.S, UiKit.INK_SOFT)
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_retire_box.add_child(warn)
	var confirm_row := UiKit.hbox(8)
	_retire_box.add_child(confirm_row)
	ConfirmRetire = UiKit.button("Confirm retire", _confirm_retire, UiKit.S, UiKit.RED)
	ConfirmRetire.name = "ConfirmRetire"
	ConfirmRetire.custom_minimum_size = Vector2(150, 34)
	confirm_row.add_child(ConfirmRetire)
	CancelRetire = UiKit.button("Keep fishing", _cancel_retire, UiKit.S, UiKit.BTN)
	CancelRetire.name = "CancelRetire"
	CancelRetire.custom_minimum_size = Vector2(150, 34)
	confirm_row.add_child(CancelRetire)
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
	var dscroll := ScrollContainer.new()
	dscroll.custom_minimum_size = Vector2(0, 600)
	dscroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(dscroll)
	var dv := UiKit.vbox(8)
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.add_child(dv)
	bank_lbl = _stat_box(dv, "In your bank", UiKit.MONEY_INK)
	scrip_lbl = _stat_box(dv, "Harbor scrip", UiKit.MONEY_INK)
	charter_lbl = UiKit.label("", UiKit.S, UiKit.INK_SOFT)
	charter_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(charter_lbl)
	var note := UiKit.label(SHARK_NOTES[Game.empire.day % SHARK_NOTES.size()] + "   — S.", UiKit.S, UiKit.RUST)
	note.rotation = deg_to_rad(-2.5)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(note)
	dv.add_child(UiKit.tag("LOAN", UiKit.INK_SOFT))
	loan_lbl = UiKit.label("", UiKit.S, UiKit.INK_SOFT)
	loan_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(loan_lbl)
	loan_bar = UiKit.bar(UiKit.MONEY_INK, 5)
	dv.add_child(loan_bar)
	var pay := UiKit.hbox(6)
	dv.add_child(pay)
	pay_half = UiKit.button("Pay half", func() -> void: Game.pay_loan(floor(_surplus() * 0.5)), UiKit.S, UiKit.BTN)
	pay_half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay.add_child(pay_half)
	pay_all = UiKit.button("Pay all", func() -> void: Game.pay_loan(Game.empire.loan_left if Game.empire.cash >= Game.empire.loan_left else _surplus()), UiKit.S, UiKit.BTN)
	pay_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay.add_child(pay_all)
	dv.add_child(UiKit.tag("TROUBLE", UiKit.INK_SOFT))
	trouble = UiKit.vbox(6)
	trouble.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dv.add_child(trouble)
	var ticket := UiKit.kraft(14)
	ticket.rotation = deg_to_rad(1.4)
	dv.add_child(ticket)
	var tv := UiKit.vbox(0)
	ticket.add_child(tv)
	tv.add_child(UiKit.tag("KITCHEN ORDER", UiKit.INK_SOFT))
	order_lbl = UiKit.label("", UiKit.S, UiKit.INK)
	order_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(order_lbl)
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
		var d := Catalog.hazard(str(h.id))
		var tv := UiKit.vbox(-2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		trouble.add_child(tv)
		var top := UiKit.hbox(6)
		tv.add_child(top)
		var n := UiKit.title(str(d.name), UiKit.M, UiKit.INK)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		top.add_child(n)
		var txt := UiKit.label(e.hazard_text(h), UiKit.S, UiKit.INK_SOFT)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.custom_minimum_size = Vector2(200, 0)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(txt)
		if e.hazard_payable(h) or bool(h.get("paid", false)):
			var b := UiKit.button("", func() -> void: Game.pay_hazard(idx), UiKit.S, UiKit.BTN)
			b.custom_minimum_size = Vector2(0, 34)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			top.add_child(b)
			refreshers.append(func() -> void:
				var em := Game.empire
				if idx >= em.hazards.size():
					return
				var hh: Dictionary = em.hazards[idx]
				if bool(hh.get("paid", false)):
					b.text = "Sorted"
					b.disabled = true
				else:
					var c := em.hazard_fix_cost(hh)
					var kind := "Pizza" if str(hh.id) == "strike" else "Repair"
					if c <= 0.0:
						b.text = "%s: free" % kind
						b.disabled = false
					else:
						b.text = "%s %s" % [kind, Num.cash(c)]
						b.disabled = em.cash < c)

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
	heading = UiKit.title("", UiKit.M, UiKit.CREAM)
	inner.add_child(heading)
	blurb = UiKit.label("", UiKit.S, UiKit.SAND)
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
	grid = HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 26)
	pad.add_child(grid)
	return v

func _ask_retire() -> void:
	if _retire_box != null:
		_retire_box.visible = true
	if RetireRun != null:
		RetireRun.disabled = true

func _cancel_retire() -> void:
	if _retire_box != null:
		_retire_box.visible = false
	if RetireRun != null:
		RetireRun.disabled = false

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
	if grid == null:
		return
	for k in tab_buttons.keys():
		var tb: Button = tab_buttons[k][0]
		UiKit.tab_style(tb, k == tab)
	heading.text = "Crew on the Coast"
	refreshers.clear()
	for c in grid.get_children():
		grid.remove_child(c)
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

func _refresh() -> void:
	if _boat:
		_refresh_boat()
		return
	var e := Game.empire
	day_lbl.text = "Day %d" % e.day
	run_lbl.text = "ATTEMPT #%d   ·   BEST DAY %s" % [e.runs, str(e.best_day) if e.best_day > 0 else "—"]
	due_lbl.text = Num.cash(e.debt_due())
	scrip_lbl.text = "%d" % e.scrip
	var ch: Dictionary = Catalog.charter(e.charter)
	charter_lbl.text = "Flying: %s" % (str(ch.get("name", "Oyster bar")) if not ch.is_empty() else "Oyster bar")
	var paid := Catalog.LOAN_TOTAL - e.loan_left
	plan_lbl.text = "Still short %s. Earn it today." % Num.cash(e.debt_short()) if e.debt_short() > 0 else "Covered, with %s to spare." % Num.cash(_surplus())
	plan_lbl.add_theme_color_override("font_color", UiKit.RUST if e.debt_short() > 0 else GOOD_INK)
	order_lbl.text = "%d hand-shucked meat  →  %s tip" % [Catalog.ORDER_SIZE, Num.cash(e.order_tip())]
	loan_lbl.text = "Still owed in total: %s" % Num.cash(e.loan_left)
	loan_bar.set_value(clampf(paid / Catalog.LOAN_TOTAL, 0.0, 1.0))
	pay_half.get_parent().visible = e.cash >= e.loan_left or _surplus() > 0.0
	pay_half.disabled = _surplus() < 2.0
	pay_all.disabled = _surplus() < 1.0 and e.cash < e.loan_left
	pay_all.text = "Clear the loan" if e.cash >= e.loan_left else "Pay all"
	UiKit.paint(pay_all, UiKit.RED if e.cash >= e.loan_left else UiKit.BTN)
	due_lbl.tooltip_text = "The daily minimum, or %d%% of your best day's take — whichever is higher. A wedding adds 35%%." % int(roundf(Catalog.SHARK_SHARE * 100.0))
	go_b.text = "Start day %d" % e.day
	if day_details_b != null:
		var parts: Array[String] = []
		if not e.hazards.is_empty():
			var hn := e.hazards.size()
			parts.append("%d hazard" % hn if hn == 1 else "%d hazards" % hn)
		if e.cash >= e.loan_left:
			parts.append("loan payoff available")
		day_details_b.text = "Day details" if parts.is_empty() else "Day details · " + " · ".join(parts)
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

func _beaches() -> void:
	var e := Game.empire
	blurb.text = "Crew work the best beach unless placed."
	if e.zones_unlocked < Catalog.ZONES.size():
		var nz := e.zones_unlocked
		var z := Catalog.zone(nz)
		var g := _buy_card(str(z.name), Color(0.45, 0.45, 0.42), func() -> bool: return Game.unlock_zone(nz))
		refreshers.append(func() -> void:
			var em := Game.empire
			g.big.text = "Gate locked"
			g.line.text = "%s\n%s per meat" % [z.oyster, Num.cash(float(z.value))]
			_price(g, em.zone_cost(nz), em.cash >= em.zone_cost(nz), "Open   %s" % Num.cash(em.zone_cost(nz))))
	for zi in range(e.zones_unlocked - 1, -1, -1):
		_beach_card(zi)
	if not e.alloc.is_empty():
		var auto := UiKit.button("Auto-place everyone", func() -> void: Game.alloc_reset(), UiKit.S, UiKit.BTN)
		auto.custom_minimum_size = Vector2(CARD_W, 44)
		grid.add_child(auto)

func _beach_card(zi: int) -> void:
	var z := Catalog.zone(zi)
	var e := Game.empire
	var owned: Array = []
	for cd in Catalog.CREW:
		if e.owned(str(cd.id)) > 0:
			owned.append(cd)
	var c := _card(str(z.name), z.accent, 170.0 + 34.0 * float(owned.size()), "", 420.0)
	var foot := c.foot as VBoxContainer
	if owned.is_empty():
		var none := UiKit.label("No crew yet", UiKit.S, UiKit.INK_SOFT)
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		foot.add_child(none)
	else:
		for cd in owned:
			var id := str(cd.id)
			var row := UiKit.hbox(4)
			foot.add_child(row)
			var who := UiKit.label(str(cd.name), UiKit.S, UiKit.INK)
			who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			who.autowrap_mode = TextServer.AUTOWRAP_OFF
			row.add_child(who)
			var minus := UiKit.button("-", func() -> void: Game.alloc_move(id, zi, -1), UiKit.S, UiKit.BTN)
			minus.custom_minimum_size = Vector2(32, 28)
			row.add_child(minus)
			var n := UiKit.label("", UiKit.XS, UiKit.INK)
			n.custom_minimum_size = Vector2(44, 0)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(n)
			var plus := UiKit.button("+", func() -> void: Game.alloc_move(id, zi, 1), UiKit.S, UiKit.BTN_GOOD)
			plus.custom_minimum_size = Vector2(32, 28)
			row.add_child(plus)
			refreshers.append(func() -> void:
				var em := Game.empire
				var k := int(em.assignment()[id][zi])
				var cap := em.slots(zi, id)
				n.text = "%d/%d" % [k, cap]
				minus.disabled = k <= 0
				plus.disabled = k >= cap or k >= em.owned(id))
	refreshers.append(func() -> void:
		var em := Game.empire
		var flag := ""
		if em.flooded(zi):
			flag = "Flooded"
		else:
			var rt := em.hazard_of("redtide")
			if not rt.is_empty() and int(rt.zone) == zi:
				flag = "Red Tide"
		c.big.text = Num.cash(em.zone_value(zi))
		c.big.add_theme_color_override("font_color", UiKit.RUST if flag != "" else UiKit.INK)
		c.line.text = ("%s today" % flag) if flag != "" else "per meat"
		c.line.add_theme_color_override("font_color", UiKit.RUST if flag != "" else UiKit.INK_SOFT))
