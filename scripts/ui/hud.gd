extends Control
class_name Hud
## Two persistent readouts. All other information is contextual or held behind the ledger key.

const SKIP_HOLD := 1.0
const STALLS := {"shop": "Tackle & Tools", "crew": "the Hiring Hall", "pets": "the Clam Hatchery", "reshell": "the Pearl Merchant"}
var avatar: Avatar
var tutorial: Tutorial
var scrip_lbl: Label
var target_lbl: Label
var short_lbl: Label
var end_hint: UiKit.Hint
var payment: UiKit.Bar
var notice_box: PanelContainer
var prompt_box: PanelContainer
var direction: BearingChevron
var distance_lbl: Label
var bank_lbl: Label
var skip_bar: UiKit.Bar
var skip_hold := 0.0
var belt: PanelContainer
var bag_bar: UiKit.Bar
var icon_spins: Array[Node3D] = []
var _spin_kick := [0.0, 0.0]
var watch: Control
var stub: PanelContainer
var prompt_hint: UiKit.Hint
var bag_lbl: Label
var meat_lbl: Label
var ledger: PanelContainer
var ledger_rows: VBoxContainer
var ledger_head: Label
var ledger_keys: HBoxContainer
var ledger_t := 0.0
var notice_title: Label
var tip: PanelContainer
var tip_title: Label
var tip_sub: Label
var tip_fx: Label
var tip_mid: VBoxContainer
var tip_div: ColorRect
var tip_price: Label
var tip_pouch: Label
var tip_note: Label
var tip_act: UiKit.Hint
var tip_alt: UiKit.Hint
var tip_item: ShopItem
var tip_t := 0.0
var tip_point := Vector2.ZERO
var ledger_title: Label
var notice: Label
var notice_left := 0.0
var last_zone := -1
var at_table := false
var shucking := false
var rake_fill := 0.0
var rake_pulse := 0.0
var bag_before := 0
var rally_pulse := 0.0
var bag_pulse := 0.0
var meat_pulse := 0.0
var bank_pulse := 0.0
var last_sale := 0.0
var sale_left := 0.0
var tutorial_box: PanelContainer
var tutorial_hint: UiKit.Hint
var tutorial_count: Label
var shuck_tip: PanelContainer
var shuck_hint: UiKit.Hint
var streak_slip: PanelContainer
var streak_title: Label
var streak_sub: Label
var streak_line: Label
var streak_dot: ColorRect
var pearl_row: HBoxContainer
var pearl_lbl: Label
var pearl_note := ""
var pearl_left := 0.0
var pearl_pulse := 0.0
var value_chip: PanelContainer
## The carried-meat value label inside the gold chip (tests read it).
var value_lbl: Label:
	get:
		return value_chip.get_node("Text") as Label if value_chip else null
var notice_dot: ColorRect

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	# Time and money live in the off-hand corner: a brass pocket watch and the IOU stub
	# tied beside the oyster bucket. Nothing floats in the top corners any more.
	watch = PocketWatch.new()
	watch.custom_minimum_size = Vector2(150, 160)
	watch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.anchor(watch, Control.PRESET_BOTTOM_LEFT, Vector2(12, -176))
	watch.rotation = deg_to_rad(-6.0)
	add_child(watch)
	stub = UiKit.kraft(14)
	stub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stub.custom_minimum_size = Vector2(198, 0)
	UiKit.anchor(stub, Control.PRESET_BOTTOM_LEFT, Vector2(172, -24))
	stub.rotation = deg_to_rad(-2.5)
	add_child(stub)
	var column := UiKit.vbox(4)
	stub.add_child(column)
	bank_lbl = UiKit.title("", UiKit.M, UiKit.MONEY_INK)
	column.add_child(bank_lbl)
	scrip_lbl = UiKit.label("", UiKit.S, UiKit.INK)
	column.add_child(scrip_lbl)
	var hair := UiKit.rule(Color(UiKit.INK_SOFT, 0.4), 0, 1)
	hair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(hair)
	target_lbl = UiKit.label("", UiKit.S, UiKit.INK)
	column.add_child(target_lbl)
	short_lbl = UiKit.label("", UiKit.S, UiKit.RUST)
	column.add_child(short_lbl)
	payment = UiKit.gauge(UiKit.RUST, 6)
	column.add_child(payment)
	end_hint = UiKit.Hint.new(UiKit.S, UiKit.INK)
	column.add_child(end_hint)
	skip_bar = UiKit.gauge(UiKit.SEA_GLASS, 5)
	column.add_child(skip_bar)

	# What you carry: labelled tally in the bottom-right corner, one right margin.
	belt = PanelContainer.new()
	belt.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	belt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.anchor(belt, Control.PRESET_BOTTOM_RIGHT, Vector2(-28, -26))
	belt.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(belt)
	var tally := UiKit.vbox(2)
	belt.add_child(tally)
	var r1 := UiKit.hbox(10)
	r1.alignment = BoxContainer.ALIGNMENT_END
	tally.add_child(r1)
	r1.add_child(_model_icon(_oyster_model(), 62))
	var fill_col := UiKit.vbox(2)
	fill_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r1.add_child(fill_col)
	bag_lbl = _chalk(UiKit.title("", UiKit.M, UiKit.CREAM))
	fill_col.add_child(bag_lbl)
	bag_bar = UiKit.gauge(UiKit.SEA_GLASS, 6)
	bag_bar.custom_minimum_size = Vector2(120, 6)
	fill_col.add_child(bag_bar)
	var bag_cap := _chalk(UiKit.label("oysters", UiKit.XS, Color(UiKit.CREAM, 0.65)))
	fill_col.add_child(bag_cap)
	var r2 := UiKit.hbox(10)
	r2.alignment = BoxContainer.ALIGNMENT_END
	tally.add_child(r2)
	r2.add_child(_model_icon(_meat_model(), 62))
	meat_lbl = _chalk(UiKit.title("", UiKit.S, UiKit.CREAM))
	meat_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r2.add_child(meat_lbl)
	value_chip = UiKit.chip("", UiKit.GOLD, UiKit.S)
	r2.add_child(value_chip)
	pearl_row = UiKit.hbox(10)
	pearl_row.alignment = BoxContainer.ALIGNMENT_END
	tally.add_child(pearl_row)
	pearl_row.add_child(UiKit.icon("pearl", 26))
	pearl_lbl = _chalk(UiKit.title("", UiKit.S, UiKit.CREAM))
	pearl_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pearl_row.add_child(pearl_lbl)
	pearl_row.hide()
	# Announcements: a slip of paper pinned at the top of the screen, clear of the edge.
	notice_box = UiKit.paper(16)
	UiKit.anchor(notice_box, Control.PRESET_CENTER_TOP, Vector2(0, 36))
	notice_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	notice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(notice_box)
	var note_row := UiKit.hbox(12)
	notice_box.add_child(note_row)
	notice_dot = ColorRect.new()
	notice_dot.custom_minimum_size = Vector2(10, 10)
	notice_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	notice_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note_row.add_child(notice_dot)
	notice_title = UiKit.title("", UiKit.M, UiKit.INK)
	notice_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	note_row.add_child(notice_title)
	notice = UiKit.label("", UiKit.S, UiKit.INK)
	notice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	note_row.add_child(notice)
	notice_box.hide()

	# Prompts over the world sit on a dark rope-edged backing, never bare.
	prompt_box = PanelContainer.new()
	prompt_box.add_theme_stylebox_override("panel", UiKit.prompt_box())
	UiKit.anchor(prompt_box, Control.PRESET_CENTER_BOTTOM, Vector2(0, -40))
	prompt_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(prompt_box)
	var cue := UiKit.hbox(11)
	prompt_box.add_child(cue)
	direction = BearingChevron.new()
	direction.custom_minimum_size = Vector2(30, 30)
	direction.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cue.add_child(direction)
	prompt_hint = UiKit.Hint.new(UiKit.S, UiKit.CREAM)
	cue.add_child(prompt_hint)
	distance_lbl = UiKit.label("", UiKit.XS, Color(UiKit.SAND, 0.75))
	distance_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cue.add_child(distance_lbl)
	prompt_box.hide()
	# The tutorial lives in its own backed hint above the IOU stub and watch,
	# with a step counter, so it never fights the centre prompt.
	tutorial_box = PanelContainer.new()
	tutorial_box.add_theme_stylebox_override("panel", UiKit.prompt_box())
	tutorial_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.anchor(tutorial_box, Control.PRESET_BOTTOM_LEFT, Vector2(12, -212))
	add_child(tutorial_box)
	var trow := UiKit.hbox(10)
	tutorial_box.add_child(trow)
	tutorial_hint = UiKit.Hint.new(UiKit.S, UiKit.CREAM)
	trow.add_child(tutorial_hint)
	tutorial_count = UiKit.label("", UiKit.XS, Color(UiKit.CREAM, 0.6))
	tutorial_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trow.add_child(tutorial_count)
	tutorial_box.hide()
	# While shucking, the hint moves into a header band above the gauge.
	shuck_tip = PanelContainer.new()
	shuck_tip.add_theme_stylebox_override("panel", UiKit.prompt_box())
	shuck_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.anchor(shuck_tip, Control.PRESET_CENTER_BOTTOM, Vector2(0, -400))
	shuck_tip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(shuck_tip)
	shuck_hint = UiKit.Hint.new(UiKit.S, UiKit.CREAM)
	shuck_tip.add_child(shuck_hint)
	shuck_tip.hide()
	# The perfect streak is one paper slip just above the gauge, never gold.
	streak_slip = UiKit.paper(12)
	streak_slip.custom_minimum_size = Vector2(520, 0)
	streak_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.anchor(streak_slip, Control.PRESET_CENTER_BOTTOM, Vector2(-260, -500))
	streak_slip.grow_horizontal = Control.GROW_DIRECTION_BOTH
	streak_slip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(streak_slip)
	var slip_col := UiKit.vbox(4)
	streak_slip.add_child(slip_col)
	var srow := UiKit.hbox(8)
	slip_col.add_child(srow)
	streak_title = UiKit.title("", UiKit.M, UiKit.INK)
	srow.add_child(streak_title)
	srow.add_child(UiKit.spacer())
	streak_sub = UiKit.label("", UiKit.XS, UiKit.INK_SOFT)
	streak_sub.size_flags_vertical = Control.SIZE_SHRINK_END
	srow.add_child(streak_sub)
	var coral_rule := UiKit.rule(UiKit.CORAL, 0, 3)
	coral_rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slip_col.add_child(coral_rule)
	var line_row := UiKit.hbox(8)
	slip_col.add_child(line_row)
	streak_dot = ColorRect.new()
	streak_dot.custom_minimum_size = Vector2(8, 8)
	streak_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	streak_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line_row.add_child(streak_dot)
	streak_line = UiKit.label("", UiKit.XS, UiKit.INK)
	streak_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line_row.add_child(streak_line)
	streak_slip.hide()

	# Tab: the notebook comes up out of your coat pocket.
	ledger = UiKit.paper(30)
	ledger.custom_minimum_size = Vector2(600, 0)
	UiKit.anchor(ledger, Control.PRESET_CENTER_BOTTOM, Vector2(-300, -24))
	ledger.grow_horizontal = Control.GROW_DIRECTION_BOTH
	ledger.grow_vertical = Control.GROW_DIRECTION_BEGIN
	ledger.rotation = deg_to_rad(-1.5)
	var lines := Ruled.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ledger.add_child(lines)
	var page := UiKit.vbox(6)
	ledger.add_child(page)
	var top := UiKit.hbox(10)
	page.add_child(top)
	ledger_title = UiKit.title("Ledger", UiKit.M, UiKit.INK)
	top.add_child(ledger_title)
	top.add_child(UiKit.spacer())
	ledger_head = UiKit.tag("", UiKit.INK_SOFT, UiKit.XS)
	ledger_head.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(ledger_head)
	ledger_rows = UiKit.vbox(0)
	page.add_child(ledger_rows)
	page.add_child(UiKit.spacer(0, 6))
	ledger_keys = UiKit.hbox(7)
	page.add_child(ledger_keys)
	ledger.hide()
	add_child(ledger)
	# The card pinned to whatever counter item you're looking at.
	tip = UiKit.paper(16)
	tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip.custom_minimum_size = Vector2(300, 0)
	add_child(tip)
	var tv := UiKit.vbox(0)
	tip.add_child(tv)
	tip_sub = UiKit.tag("", UiKit.INK_SOFT, UiKit.XS)
	tv.add_child(tip_sub)
	tip_title = UiKit.title("", UiKit.M, UiKit.INK)
	tv.add_child(tip_title)
	tip_fx = UiKit.label("", UiKit.S, UiKit.INK)
	tip_fx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_fx.custom_minimum_size.x = 300
	tv.add_child(tip_fx)
	tip_mid = UiKit.vbox(-4)
	tv.add_child(tip_mid)
	tip_div = UiKit.rule(UiKit.RULE_INK, 0, 1)
	tip_div.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(tip_div)
	var prow := UiKit.hbox(8)
	tv.add_child(prow)
	tip_price = UiKit.title("", UiKit.M, UiKit.MONEY_INK)
	tip_price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prow.add_child(tip_price)
	prow.add_child(UiKit.spacer())
	tip_pouch = UiKit.label("", UiKit.XS, UiKit.INK_SOFT)
	tip_pouch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prow.add_child(tip_pouch)
	tip_note = UiKit.label("", UiKit.S, UiKit.INK_SOFT)
	tip_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_note.custom_minimum_size.x = 300
	tv.add_child(tip_note)
	tip_act = UiKit.Hint.new(UiKit.S, UiKit.INK)
	tv.add_child(tip_act)
	tip_alt = UiKit.Hint.new(UiKit.S, UiKit.INK_SOFT)
	tv.add_child(tip_alt)
	tip.hide()
	tutorial = Tutorial.new()
	tutorial.avatar = avatar
	add_child(tutorial)
	Game.toast.connect(push_toast)
	Game.banner.connect(show_banner)
	Game.sold.connect(_on_sale)
	avatar.raked.connect(_on_raked)
	avatar.shucked.connect(_on_shucked)

func _chalk(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.05, 0.75))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)
	return l

## A plain chevron that turns toward the objective: an arrow, not a button.
class BearingChevron extends Control:
	var heading := 0.0

	func _draw() -> void:
		var c := size * 0.5
		var u := minf(size.x, size.y) / 30.0
		var pts := PackedVector2Array()
		for pt: Vector2 in [Vector2(0, -11), Vector2(7, 2), Vector2(0, -2), Vector2(-7, 2)]:
			pts.append(c + pt.rotated(heading) * u)
		draw_colored_polygon(pts, Color(0.02, 0.04, 0.05, 0.7))
		var fg := PackedVector2Array()
		for pt: Vector2 in [Vector2(0, -10), Vector2(6, 2), Vector2(0, -1), Vector2(-6, 2)]:
			fg.append(c + pt.rotated(heading) * u)
		draw_colored_polygon(fg, UiKit.CREAM)

## Hint action lines read bold; Hint rebuilds its labels, so re-assert after showing.
func _bold_hint(h: UiKit.Hint) -> void:
	for n in h.get_children():
		if n is Label:
			(n as Label).add_theme_font_override("font", UiKit.bold())

## A brass pocket watch: the hand sweeps once per working day, the last half
## minute is painted rust, and it trembles when the shark's money isn't there yet.
class PocketWatch extends Control:
	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var e := Game.empire
		var r := minf(size.x, size.y - 14.0) * 0.43
		var c := Vector2(size.x * 0.5, size.y - r - 12.0)
		var frac := clampf(1.0 - e.day_left / Catalog.DAY_SECONDS, 0.0, 1.0)
		var late := e.day_left <= 30.0 and not e.can_skip_day()
		if late:
			c += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 1.4
		var brass := Color("c99a45")
		var dark := Color("6f4c1d")
		draw_circle(c + Vector2(4, 6), r + 9.0, Color(0, 0, 0, 0.35))
		draw_arc(c + Vector2(0, -r - 15.0), 9.0, 0.0, TAU, 24, dark, 5.0, true)
		draw_arc(c + Vector2(0, -r - 15.0), 9.0, 0.0, TAU, 24, brass, 3.0, true)
		draw_rect(Rect2(c + Vector2(-6, -r - 12.0), Vector2(12, 8)), brass)
		draw_circle(c, r + 9.0, dark)
		draw_circle(c, r + 7.0, brass)
		draw_arc(c, r + 4.0, PI * 1.1, PI * 1.6, 16, Color(1, 1, 1, 0.35), 2.0, true)
		draw_circle(c, r, Color("f3ead2"))
		var start := -PI * 0.5
		var dusk := 1.0 - 30.0 / Catalog.DAY_SECONDS
		draw_arc(c, r - 7.0, start + TAU * dusk, start + TAU, 24, Color(UiKit.RUST, 0.85), 6.0, true)
		draw_arc(c, r - 7.0, start, start + TAU * frac, 48, Color(UiKit.INK, 0.22), 6.0, true)
		for i in 12:
			var a := start + TAU * i / 12.0
			var d := Vector2(cos(a), sin(a))
			draw_line(c + d * (r - 3.0), c + d * (r - (11.0 if i % 3 == 0 else 7.0)), UiKit.INK, 2.0 if i % 3 == 0 else 1.2, true)
		var f := UiKit.sign_font()
		var secs := ceili(e.day_left)
		var ink := UiKit.RUST if late else UiKit.INK
		draw_string(f, c + Vector2(-r, -r * 0.18), "%d:%02d" % [secs / 60, secs % 60], HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, UiKit.M, ink)
		draw_string(f, c + Vector2(-r, r * 0.62), "Day %d" % e.day, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, UiKit.S, UiKit.INK_SOFT)
		var hand := Vector2(cos(start + TAU * frac), sin(start + TAU * frac))
		draw_line(c - hand * 8.0, c + hand * (r - 12.0), ink, 3.0, true)
		draw_circle(c, 4.5, brass)
		draw_circle(c, 2.0, dark)

## A real little 3D model turning on a turntable, drawn into the HUD (the tally's symbols).
func _model_icon(model: Node3D, px: int) -> TextureRect:
	var vp := SubViewport.new()
	vp.size = Vector2i(px * 2, px * 2)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("b9c4c8")
	env.environment.ambient_light_energy = 0.4
	vp.add_child(env)
	var key := DirectionalLight3D.new()
	key.light_color = Color("ffe2b8")
	key.light_energy = 0.95
	key.rotation_degrees = Vector3(-50, 35, 0)
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color("9fd2e0")
	rim.light_energy = 0.9
	rim.rotation_degrees = Vector3(-15, -150, 0)
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 36.0
	cam.position = Vector3(0, 0.78, 1.15)
	cam.rotation_degrees = Vector3(-32, 0, 0)
	vp.add_child(cam)
	var spin := Node3D.new()
	spin.name = "Spin"
	vp.add_child(spin)
	spin.add_child(model)
	icon_spins.append(spin)
	var t := TextureRect.new()
	t.texture = vp.get_texture()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t

func _oyster_model() -> Node3D:
	var z := Catalog.zone(0)
	var m := MeshFactory.oyster((z.shell as Color).darkened(0.05), z.meat, false)
	m.scale = Vector3.ONE * 0.8
	m.position.y = -0.05
	return m

## A shucked oyster: the meat sitting in its bottom shell.
func _meat_model() -> Node3D:
	var z := Catalog.zone(0)
	var n := Node3D.new()
	var shell := MeshFactory.shell(0.52, 0.66, 0.16, (z.shell as Color).darkened(0.2), true)
	shell.scale = Vector3(1.0, -0.42, 1.25)
	n.add_child(shell)
	var meat := MeshFactory.meat_blob((z.meat as Color).lerp(Color("e5a58a"), 0.35))
	meat.scale = Vector3(1.5, 1.0, 1.6)
	meat.position.y = 0.06
	n.add_child(meat)
	n.scale = Vector3.ONE * 0.84
	return n

## Faint blue rules and a red margin, like a pocket notebook.
class Ruled extends Control:
	func _draw() -> void:
		var y := 64.0
		while y < size.y - 8.0:
			draw_line(Vector2(6, y), Vector2(size.x - 6, y), Color(0.35, 0.5, 0.65, 0.22), 1.0)
			y += 31.0
		draw_line(Vector2(22, 0), Vector2(22, size.y), Color(0.75, 0.3, 0.25, 0.35), 1.5)

func _on_raked(progress: float) -> void:
	rake_fill = progress
	rake_pulse = 1.0

func _on_shucked(result: Dictionary) -> void:
	if result.opened:
		_spin_kick[1] = 1.0
	if result.get("rally", false):
		rally_pulse = 1.2
	if result.opened:
		meat_pulse = 1.0

func _on_sale(amount: float, hand_sale: bool) -> void:
	# Standing on a dock can drain the crew's crates once a second. Give the
	# full receipt only to a delivery, never a stream of tiny automatic sales.
	if hand_sale:
		last_sale = amount
		sale_left = 2.15
		bank_pulse = 1.0

func _pulse(label: Control, strength: float) -> void:
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2.ONE * (1.0 + 0.13 * sin(PI * strength) * strength)

func _feedback(dt: float, e: Empire) -> void:
	if e.bag_count() > bag_before:
		bag_pulse = 1.0
		_spin_kick[0] = 1.0
	bag_before = e.bag_count()
	rally_pulse = maxf(0.0, rally_pulse - dt)
	bag_pulse = maxf(0.0, bag_pulse - dt * 3.8)
	meat_pulse = maxf(0.0, meat_pulse - dt * 3.8)
	for i in icon_spins.size():
		_spin_kick[i] = maxf(0.0, float(_spin_kick[i]) - dt * 2.5)
		icon_spins[i].rotation.y += dt * (0.5 + 9.0 * float(_spin_kick[i]))
		icon_spins[i].position.y = 0.04 * sin(PI * float(_spin_kick[i]))
	bank_pulse = maxf(0.0, bank_pulse - dt * 2.4)
	rake_pulse = maxf(0.0, rake_pulse - dt * (3.5 if rake_fill >= 1.0 else 1.5))
	_pulse(bag_lbl, bag_pulse)
	_pulse(meat_lbl, meat_pulse)
	_pulse(bank_lbl, bank_pulse)
	meat_lbl.add_theme_color_override("font_color", UiKit.CREAM.lerp(UiKit.SAND, meat_pulse))

func _draw_rake(c: Vector2) -> void:
	var done := rake_fill >= 1.0
	var radius := 16.0 + (11.0 * (1.0 - rake_pulse) if done else 3.0 * rake_pulse)
	var alpha := minf(1.0, rake_pulse * 3.0)
	var start := -PI * 0.5
	draw_arc(c, radius, start, start + TAU, 48, Color(0.03, 0.05, 0.05, alpha * 0.55), 6.0, true)
	draw_arc(c, radius, start, start + TAU * rake_fill, 48, Color(UiKit.GOLD if done else UiKit.CREAM, alpha), 3.5, true)

func _cam() -> Camera3D:
	return get_viewport().get_camera_3d()

## Pin a card above whatever counter item the crosshair rests on, with a thread down to it.
func _update_tip(dt: float) -> void:
	var item: ShopItem = null
	if avatar.input_enabled and is_instance_valid(avatar.hovered) and avatar.hovered is ShopItem:
		item = avatar.hovered as ShopItem
	var cam := _cam()
	if item == null or not item.available() or cam == null or cam.is_position_behind(item.tip_anchor()):
		tip.hide()
		tip_item = null
		return
	tip_t -= dt
	if item != tip_item or tip_t <= 0.0:
		if item != tip_item:
			tip.modulate.a = 0.0
			Sfx.play("tick", -18.0, 1.6)
		tip_item = item
		tip_t = 0.15
		_fill_tip(item.info())
	tip.modulate.a = minf(1.0, tip.modulate.a + dt * 8.0)
	var p := cam.unproject_position(item.tip_anchor())
	var sz := tip.get_combined_minimum_size()
	tip.size = sz
	var r := get_viewport_rect()
	tip.position = Vector2(clampf(p.x - sz.x * 0.5, 12.0, r.size.x - sz.x - 12.0), clampf(p.y - sz.y - 46.0, 12.0, r.size.y - sz.y - 12.0))
	tip_point = p
	tip.show()

func _fill_tip(d: Dictionary) -> void:
	var can := bool(d.get("can", false))
	# Eyebrow, name, one effect line, a divider, then the price row (price left,
	# pouch right). Every line always shows, so the card never reflows.
	tip_title.text = str(d.get("title", ""))
	tip_sub.text = str(d.get("sub", ""))
	tip_sub.visible = tip_sub.text != ""
	var pouch := ""
	var rest: Array = []
	for line in d.get("lines", []):
		if pouch == "" and "in your pouch" in str(line):
			pouch = str(line)
		else:
			rest.append(str(line))
	tip_fx.text = str(rest[0]) if not rest.is_empty() else ""
	tip_fx.visible = tip_fx.text != ""
	for c in tip_mid.get_children():
		tip_mid.remove_child(c)
		c.queue_free()
	for line in rest.slice(1):
		var l := UiKit.label(str(line), UiKit.S, UiKit.INK_SOFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 300
		tip_mid.add_child(l)
	tip_mid.visible = tip_mid.get_child_count() > 0
	var price := str(d.get("price", ""))
	if pouch == "" and "$" in price:
		pouch = "%s cash in hand" % Num.cash(Game.empire.cash)
	tip_price.text = price
	tip_price.visible = price != ""
	tip_pouch.text = pouch
	tip_pouch.visible = price != "" and pouch != ""
	tip_price.add_theme_color_override("font_color", UiKit.MONEY_INK if can else UiKit.INK_SOFT)
	tip_div.visible = price != ""
	var note := str(d.get("note", ""))
	tip_note.text = note
	tip_note.visible = note != ""
	tip_note.add_theme_color_override("font_color", UiKit.MONEY_INK if "$" in note else UiKit.INK_SOFT)
	var act := str(d.get("act", ""))
	tip_act.visible = act != ""
	if act != "":
		tip_act.show_text("[%s] %s" % [Settings.key("interact"), act], UiKit.INK if can else Color(UiKit.INK, 0.45))
	var alt := str(d.get("alt", ""))
	tip_alt.visible = alt != ""
	if alt != "":
		tip_alt.show_text("[%s] %s" % [Settings.key("use"), alt])


## Dawn: the clock waits while you walk the stalls.
func _dawn_view(e: Empire) -> void:
	var pre := e.at_boathouse()
	bank_lbl.text = Num.cash(e.cash)
	if pre:
		scrip_lbl.text = "%d scrip (+%d)" % [e.scrip, e.run_scrip] if e.run_scrip > 0 else "%d scrip" % e.scrip
	scrip_lbl.visible = pre
	var short := maxf(0.0, e.debt_due() - e.cash)
	target_lbl.text = "of %s due tonight" % Num.cash(e.debt_due())
	target_lbl.add_theme_color_override("font_color", UiKit.INK)
	short_lbl.visible = short > 0.0
	short_lbl.text = "Short %s" % Num.cash(short) if short > 0.0 else ""
	payment.visible = short > 0.0
	payment.set_value(clampf(e.cash / maxf(1.0, e.debt_due()), 0, 1))
	# The hold does nothing while stepped up to a counter (blocked by not at_table),
	# so the hint waits until you step back.
	end_hint.visible = avatar.input_enabled and not avatar.seated
	if end_hint.visible:
		if pre:
			end_hint.show_text("Hold [%s] to launch" % Settings.key("end_day"))
		else:
			end_hint.show_text("Hold [%s] to start day %d" % [Settings.key("end_day"), e.day])
		_bold_hint(end_hint)
	skip_bar.visible = skip_hold > 0.01
	skip_bar.set_value(skip_hold / SKIP_HOLD)
	belt.hide()
	ledger.hide()
	stub.show()
	notice_left = maxf(0.0, notice_left - get_process_delta_time())
	notice_box.visible = avatar.input_enabled and notice_left > 0
	notice_box.modulate.a = minf(1.0, notice_left * 3.0)
	direction.hide()
	distance_lbl.hide()
	var text := ""
	if avatar.input_enabled and not tip.visible:
		if avatar.counter != "":
			text = "Look over the goods   ·   [%s] Step back" % Settings.key("use")
		elif avatar.station != null and STALLS.has(avatar.station.kind):
			text = "[%s] Step up to %s" % [Settings.key("use"), STALLS[avatar.station.kind]]
		else:
			text = "[%s] Back to the clipboard" % Settings.key("ledger")
	prompt_box.visible = text != ""
	if text != "":
		prompt_hint.show_text(text, UiKit.CREAM)
		_center(prompt_box)
		prompt_box.offset_bottom = -30
		prompt_box.offset_top = prompt_box.offset_bottom - prompt_box.get_combined_minimum_size().y
func _center(strip: PanelContainer) -> void:
	var half := strip.get_combined_minimum_size().x * 0.5
	strip.offset_left = -half
	strip.offset_right = half

func _set_prompt(receipt: bool) -> void:
	if tip.visible:
		prompt_box.hide()
		return
	direction.hide()
	distance_lbl.hide()
	var text := _prompt()
	prompt_box.visible = not text.is_empty()
	prompt_hint.show_text(text, UiKit.GOLD if receipt else UiKit.CREAM)
	_pulse(prompt_hint, bank_pulse if receipt else 0.0)
	_center(prompt_box)
	prompt_box.offset_bottom = -30
	prompt_box.offset_top = prompt_box.offset_bottom - prompt_box.get_combined_minimum_size().y

func minimal(on: bool) -> void:
	at_table = on
	tutorial.visible = not on

func push_toast(text: String, color: Color) -> void:
	# Pearl finds flash beside the belt tally instead of pinning a slip up top.
	if text.begins_with("+") and text.ends_with("pearls"):
		pearl_note = text
		pearl_left = 2.0
		pearl_pulse = 1.0
		return
	if not visible or at_table:
		return
	notice_title.hide()
	var money := color.is_equal_approx(UiKit.GOLD)
	notice.text = text
	notice.add_theme_font_override("font", UiKit.sign_font() if money else UiKit.font())
	notice.add_theme_color_override("font_color", UiKit.MONEY_INK if money else _ink(color))
	notice_dot.color = _dot_color(color)
	_center(notice_box)
	if not notice_box.visible or notice_left <= 0.3:
		notice_box.show()
		UiKit.drop_in(notice_box, Vector2(0, -50), randf_range(-1.5, 1.5))
	notice_left = 2.3

## Chalk colours become the matching ink on paper.
func _ink(c: Color) -> Color:
	if c.is_equal_approx(UiKit.GOLD):
		return UiKit.MONEY_INK
	if c.is_equal_approx(UiKit.RED):
		return UiKit.RUST
	if c.is_equal_approx(UiKit.GREEN):
		return UiKit.SEA_DEEP
	return UiKit.INK

## The slip's category dot: sea-glass for good news, rust for the shark,
## coral for warnings, quiet ink for everything else.
func _dot_color(c: Color) -> Color:
	if c.is_equal_approx(UiKit.GOLD) or c.is_equal_approx(UiKit.GREEN):
		return UiKit.SEA_GLASS
	if c.g > 0.7 and c.b > 0.55 and c.r < 0.7:
		return UiKit.SEA_GLASS
	if c.is_equal_approx(UiKit.RED) or c.is_equal_approx(UiKit.RUST):
		return UiKit.RUST
	if c.r > 0.85 and c.g < 0.7:
		return UiKit.CORAL if c.g > 0.55 else UiKit.RUST
	return UiKit.INK_SOFT

func show_banner(title: String, subtitle: String, color: Color) -> void:
	push_toast(subtitle, UiKit.CREAM)
	if notice_left > 0.0:
		notice_title.text = title.capitalize() if title == title.to_upper() else title
		var money := color.is_equal_approx(UiKit.GOLD)
		notice_title.add_theme_color_override("font_color", UiKit.MONEY_INK if money else _ink(color))
		if money:
			notice.add_theme_font_override("font", UiKit.sign_font())
			notice.add_theme_color_override("font_color", UiKit.MONEY_INK)
		notice_dot.color = _dot_color(color)
		notice_title.show()
		notice_left = 3.0
		_center(notice_box)

func _ledger_compact(e: Empire) -> bool:
	var owned_types := 0
	for c in Catalog.CREW:
		if e.owned(str(c.id)) > 0:
			owned_types += 1
	var notes := 0
	for h in e.hazards:
		if not h.get("paid", false):
			notes += 1
	if e.event_id != "":
		notes += 1
	return owned_types >= 3 or notes >= 2 or owned_types + notes >= 4

func _show_ledger(e: Empire) -> void:
	ledger_head.text = "Run %d  ·  Day %d  ·  %s" % [e.runs, e.day, e.rank_name()]
	for c in ledger_rows.get_children():
		ledger_rows.remove_child(c)
		c.queue_free()
	var compact := _ledger_compact(e)
	var min_w := 940.0 if compact else 600.0
	var note_w := 400 if compact else 520
	ledger.custom_minimum_size.x = min_w
	var run_p: Control = ledger_rows
	var purse_p: Control = ledger_rows
	var tonight_p: Control = ledger_rows
	var crew_p: Control = ledger_rows
	var water_p: Control = ledger_rows
	var next_p: Control = ledger_rows
	if compact:
		var cols := UiKit.hbox(18)
		ledger_rows.add_child(cols)
		var left := UiKit.vbox(0)
		var right := UiKit.vbox(0)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(left)
		cols.add_child(right)
		run_p = left
		purse_p = left
		tonight_p = left
		crew_p = right
		water_p = right
		next_p = right
	_ledger_run_page(e, run_p, note_w)
	_ledger_purse_page(e, purse_p)
	_ledger_tonight_page(e, tonight_p)
	_ledger_crew_page(e, crew_p)
	_ledger_water_page(e, water_p, note_w)
	if not tutorial.active:
		_ledger_next_page(e, next_p, note_w)
	_fit_ledger(min_w)

## Keep the paper centered above the bottom edge at its final wrapped size.
func _fit_ledger(min_w: float) -> void:
	ledger.custom_minimum_size.x = min_w
	var want := ledger.get_combined_minimum_size()
	var w := maxf(want.x, min_w)
	var h := want.y
	ledger.offset_left = -w * 0.5
	ledger.offset_right = w * 0.5
	ledger.offset_bottom = -24
	ledger.offset_top = -24 - h
	ledger.size = Vector2(w, h)

func _ledger_run_page(e: Empire, parent: Control, note_w := 520) -> void:
	_ledger_section_in(parent, "Run")
	if e.run_scrip > 0:
		_ledger_line_in(parent, "Scrip", "%d (+%d this run)" % [e.scrip, e.run_scrip], UiKit.INK)
	else:
		_ledger_line_in(parent, "Scrip", "%d" % e.scrip, UiKit.INK)
	var ch := Catalog.charter(e.charter)
	_ledger_line_in(parent, "Charter", str(ch.get("name", e.charter)), UiKit.INK)
	_ledger_note_in(parent, str(ch.get("desc", "")), UiKit.INK_SOFT, note_w)

func _ledger_purse_page(e: Empire, parent: Control) -> void:
	_ledger_section_in(parent, "Purse")
	_ledger_line_in(parent, "In the bank", Num.cash(e.cash), UiKit.MONEY_INK)
	_ledger_line_in(parent, "Pearls", str(e.pearls), UiKit.INK)
	if e.shells > 0:
		_ledger_line_in(parent, "Golden shells", str(e.shells), UiKit.MONEY_INK)
	_ledger_line_in(parent, "Still owed in total", Num.cash(e.loan_left), UiKit.RUST)
	var paid := UiKit.gauge(UiKit.MONEY_INK, 6)
	paid.set_value(clampf(1.0 - e.loan_left / maxf(1.0, Catalog.LOAN_TOTAL), 0, 1))
	parent.add_child(paid)

func _ledger_tonight_page(e: Empire, parent: Control) -> void:
	_ledger_section_in(parent, "Tonight")
	var covered := e.can_skip_day()
	_ledger_line_in(parent, "The shark's cut", Num.cash(e.debt_due()), UiKit.RUST)
	var repay := UiKit.gauge(UiKit.SEA_DEEP if covered else UiKit.RUST, 6)
	repay.set_value(clampf(e.cash / maxf(1.0, e.debt_due()), 0, 1))
	parent.add_child(repay)
	var order := "Delivered!" if e.hand_delivered >= Catalog.ORDER_SIZE else "%d / %d meat  ·  %s tip" % [e.hand_delivered, Catalog.ORDER_SIZE, Num.cash(e.order_tip())]
	_ledger_line_in(parent, "Kitchen order", order, UiKit.SEA_DEEP if e.hand_delivered >= Catalog.ORDER_SIZE else UiKit.INK)

func _ledger_crew_page(e: Empire, parent: Control) -> void:
	if e.crew.is_empty():
		return
	_ledger_section_in(parent, "Crew")
	_ledger_line_in(parent, "Output", Num.rate(e.passive_income()), UiKit.MONEY_INK)
	var asg := e.assignment()
	for c in Catalog.CREW:
		var id := str(c.id)
		if e.owned(id) == 0:
			continue
		var working := 0.0
		for z in e.zones_unlocked:
			working += float(asg[id][z]) * e.hazard_mult(id, z)
		var rate := e.unit_rate(id) * e.crew_mult() * working
		_ledger_line_in(parent, "%s  %d / %d" % [c.name, e.owned(id), e.total_slots(id)], Num.rate(rate) if rate > 0 else "Idle", UiKit.MONEY_INK if rate > 0 else UiKit.INK_SOFT)
	_ledger_line_in(parent, "Bins  ·  crates", "%s  ·  %s" % [Num.short(e.bin_total()), Num.short(e.crate_total())], UiKit.INK)
	if e.rally_left > 0:
		_ledger_line_in(parent, "All hands!", "+50%%  ·  %ds" % ceili(e.rally_left), UiKit.SEA_DEEP)

func _ledger_water_page(e: Empire, parent: Control, note_w := 520) -> void:
	var notes: Array = []
	for h in e.hazards:
		if not h.get("paid", false):
			var d := Catalog.hazard(str(h.get("id", "")))
			notes.append([str(d.get("name", "Trouble")).capitalize(), e.hazard_text(h), UiKit.CORAL])
	if e.event_id != "":
		var title := str(e.event_id).replace("_", " ").capitalize()
		var desc := ""
		for ev in Catalog.EVENTS:
			if str(ev.id) == e.event_id:
				desc = str(ev.desc)
		notes.append([title, "%s  ·  %ds left" % [desc, ceili(e.event_left)], UiKit.SEA_GLASS])
	if notes.is_empty():
		return
	_ledger_section_in(parent, "On the water")
	for n in notes:
		_ledger_hazard_row(parent, str(n[0]), str(n[1]), n[2], note_w)

## Hazard and event rows: a colour dot, an ink title and a soft effect line.
func _ledger_hazard_row(parent: Control, title_text: String, body_text: String, dot: Color, width := 520) -> void:
	var row := UiKit.hbox(8)
	parent.add_child(row)
	var d := ColorRect.new()
	d.color = dot
	d.custom_minimum_size = Vector2(10, 10)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(d)
	var col := UiKit.vbox(0)
	row.add_child(col)
	col.add_child(UiKit.label(title_text, UiKit.S, UiKit.INK))
	var fx := UiKit.label(body_text, UiKit.XS, UiKit.INK_SOFT)
	fx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fx.custom_minimum_size.x = width
	col.add_child(fx)

func _ledger_next_page(e: Empire, parent: Control, note_w := 520) -> void:
	_ledger_section_in(parent, "Next")
	_ledger_note_in(parent, e.next_goal(), UiKit.INK, note_w)

func _ledger_keys() -> void:
	for c in ledger_keys.get_children():
		ledger_keys.remove_child(c)
		c.queue_free()
	ledger_keys.add_child(UiKit.input_icon("menu_map", 38))
	ledger_keys.add_child(UiKit.label("Map", UiKit.S, UiKit.INK_SOFT))
	ledger_keys.add_child(UiKit.spacer(4))
	ledger_keys.add_child(UiKit.spacer())
	ledger_keys.add_child(UiKit.name_icon(Settings.pause_key(), 38))
	ledger_keys.add_child(UiKit.label("Pause", UiKit.S, UiKit.INK_SOFT))

func _ledger_section_in(parent: Control, text: String) -> void:
	var l := UiKit.title(text, UiKit.M, UiKit.INK)
	if parent.get_child_count() > 0:
		parent.add_child(UiKit.spacer(0, 6))
	parent.add_child(l)

func _ledger_line_in(parent: Control, name: String, value: String, color: Color) -> void:
	parent.add_child(UiKit.leader_row(name, value, color, UiKit.INK_SOFT, UiKit.S))

func _ledger_note_in(parent: Control, text: String, color: Color, width := 520) -> void:
	var l := UiKit.label(text, UiKit.S, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	parent.add_child(l)
## Everything the ledger currently says, for tests.
func ledger_text() -> String:
	var parts: Array[String] = []
	for l in ledger_rows.find_children("*", "Label", true, false):
		parts.append((l as Label).text)
	return "\n".join(parts)
func _process(dt: float) -> void:
	if not visible or avatar == null:
		return
	var e := Game.empire
	_skip_input(e, dt)
	_update_tip(dt)
	if e.phase == "prep":
		_dawn_view(e)
		queue_redraw()
		return
	if e.phase != "work":
		return
	_feedback(dt, e)
	var seconds := ceili(e.day_left)
	var covered := e.can_skip_day()
	bank_lbl.text = Num.cash(e.cash)
	scrip_lbl.visible = false
	var short := maxf(0.0, e.debt_due() - e.cash)
	target_lbl.text = "of %s due tonight" % Num.cash(e.debt_due()) if not covered else "Paid up for tonight"
	target_lbl.add_theme_color_override("font_color", UiKit.SEA_DEEP if covered else UiKit.INK)
	short_lbl.visible = not covered and short > 0.0
	short_lbl.text = "Short %s" % Num.cash(short) if not covered and short > 0.0 else ""
	payment.visible = not covered
	payment.set_value(clampf(e.cash / maxf(1.0, e.debt_due()), 0, 1))
	end_hint.visible = covered and not at_table
	if end_hint.visible:
		end_hint.show_text("Hold [%s] to call it a day" % Settings.key("end_day"))
		_bold_hint(end_hint)
	skip_bar.visible = skip_hold > 0.01
	skip_bar.set_value(skip_hold / SKIP_HOLD)

	var ledger_held := avatar.input_enabled and Input.is_action_pressed("ledger")
	# While a counter card is pinned the hold belongs to it (extra lines above):
	# the full ledger stays away so the two never overlap.
	ledger.visible = ledger_held and not tip.visible
	stub.visible = not ledger.visible
	var reading := ledger.visible
	if reading:
		if ledger_t <= 0.0:
			_ledger_keys()
			_show_ledger(e)
			UiKit.drop_in(ledger, Vector2(0, 160), -1.5)
			Sfx.play("swing", -12.0, 1.4)
		ledger_t -= dt
		if ledger_t <= 0.0:
			ledger_t = 0.3
			_show_ledger(e)
	else:
		ledger_t = 0.0
	var playing := not at_table and not reading and avatar.input_enabled
	shucking = playing and avatar.station != null and avatar.station.kind == "bench" and e.has_oysters()
	belt.visible = playing and (e.has_oysters() or e.meat_count > 0)
	bag_lbl.text = "%d / %d" % [e.bag_count(), e.bag_capacity()]
	bag_lbl.add_theme_color_override("font_color", UiKit.SAND if e.bag_full() else UiKit.CREAM)
	bag_bar.set_value(float(e.bag_count()) / maxf(1.0, float(e.bag_capacity())))
	meat_lbl.text = "%d meat" % e.meat_count
	UiKit.set_chip(value_chip, Num.cash(e.meat_value * e.hand_mult()))
	value_chip.visible = e.meat_count > 0
	pearl_row.visible = e.pearls > 0
	pearl_lbl.text = "%d" % e.pearls
	belt.offset_left = belt.offset_right - belt.get_combined_minimum_size().x
	sale_left = maxf(0.0, sale_left - dt)
	pearl_left = maxf(0.0, pearl_left - dt)
	pearl_pulse = maxf(0.0, pearl_pulse - dt * 2.4)
	_pulse(pearl_lbl, pearl_pulse)
	var zone := WorldBuilder.zone_at(avatar.global_position.x)
	if zone != last_zone:
		if last_zone >= 0:
			push_toast(Catalog.zone(zone).name, UiKit.CREAM)
		last_zone = zone
	notice_left = maxf(0.0, notice_left - dt)
	notice_box.visible = playing and notice_left > 0
	notice_box.modulate.a = minf(1.0, notice_left * 3.0)
	if playing:
		_set_prompt(sale_left > 0.0 and not shucking and not avatar.focus_lost)
		_update_tutorial_box(playing and not shucking)
		_update_shuck_bands(e, playing)
	elif at_table and not tip.visible:
		direction.hide()
		distance_lbl.hide()
		var at_stall := avatar.counter != ""
		var text := "Look over the goods   ·   [%s] Step back" % Settings.key("use") if at_stall else _table_prompt()
		prompt_hint.show_text(text, UiKit.CREAM)
		prompt_box.show()
		_center(prompt_box)
		prompt_box.offset_bottom = -30
		prompt_box.offset_top = prompt_box.offset_bottom - prompt_box.get_combined_minimum_size().y
	else:
		prompt_box.hide()
		tutorial_box.hide()
		shuck_tip.hide()
		streak_slip.hide()
	queue_redraw()

## The tutorial hint sits above the IOU stub and watch, with a step counter.
func _update_tutorial_box(show: bool) -> void:
	if not show or not tutorial.active:
		tutorial_box.hide()
		return
	tutorial_hint.show_text(tutorial.hint, UiKit.CREAM)
	tutorial_count.text = "%d / %d" % [tutorial.step + 1, Tutorial.TOTAL]
	tutorial_box.show()
	var w := tutorial_box.get_combined_minimum_size()
	tutorial_box.offset_left = 12.0
	tutorial_box.offset_right = 12.0 + w.x
	tutorial_box.offset_bottom = -212.0
	tutorial_box.offset_top = -212.0 - w.y

## While shucking, the hint and the streak live in bands above the gauge.
func _update_shuck_bands(e: Empire, playing: bool) -> void:
	var s := get_viewport_rect().size
	var gy := s.y * 0.66
	if playing and shucking and e.perfect_streak == 0:
		shuck_hint.show_text("[%s] Tap when the marker hits gold" % Settings.key("interact"), UiKit.CREAM)
		shuck_tip.show()
		_center(shuck_tip)
		shuck_tip.offset_bottom = gy - 76.0 - s.y
		shuck_tip.offset_top = shuck_tip.offset_bottom - shuck_tip.get_combined_minimum_size().y
	else:
		shuck_tip.hide()
	if playing and shucking and e.perfect_streak >= 1:
		streak_title.text = "Perfect ×%d" % e.perfect_streak
		streak_sub.text = "%d per crack" % e.streak_batch() if e.streak_batch() > 1 else ""
		if e.rally_left > 0.0:
			streak_dot.color = UiKit.SEA_GLASS
			streak_line.text = "All hands · crew +50%% · %d s" % ceili(e.rally_left)
		else:
			var need := Catalog.RALLY_STREAK - e.perfect_streak % Catalog.RALLY_STREAK
			streak_dot.color = Color(UiKit.SEA_GLASS, 0.35)
			streak_line.text = "Rally the crew in %d perfect cracks" % need
		streak_slip.show()
		var w := streak_slip.get_combined_minimum_size()
		streak_slip.offset_left = -w.x * 0.5
		streak_slip.offset_right = w.x * 0.5
		streak_slip.offset_bottom = gy - 18.0 - s.y
		streak_slip.offset_top = streak_slip.offset_bottom - w.y
	else:
		streak_slip.hide()

func _prompt() -> String:
	var e := Game.empire
	var act := Settings.key("interact")
	var use := Settings.key("use")
	if avatar.focus_lost:
		return "[A] Resume control" if Settings.pad_active else "Click to resume control"
	if shucking:
		# The gauge carries its own header band and streak slip while shucking.
		return ""
	if sale_left > 0.0:
		var detail := "Order %d / %d" % [e.hand_delivered, Catalog.ORDER_SIZE] if e.hand_delivered < Catalog.ORDER_SIZE else "Order delivered!"
		var settle := clampf((2.15 - sale_left) / 0.28, 0.0, 1.0)
		var shown := last_sale * (1.0 - pow(1.0 - settle, 3.0))
		return "+%s   ·   %s" % [Num.cash(shown), detail]
	var st := avatar.station
	if st != null:
		match st.kind:
			"bin":
				return "[%s] Deposit bucket" % act if e.has_oysters() else ""
			"shop", "crew", "pets", "reshell":
				return "[%s] Browse %s" % [use, STALLS.get(st.kind, "the counter")]
			"gamble":
				return "[%s] Sit with Old Gus" % use if e.gamble_max() >= 1 else ""
			"gate":
				if not e.can_enter(st.zone_i):
					return "%s   ·   %s at dawn" % [Catalog.zone(st.zone_i).name, Num.cash(e.zone_cost(st.zone_i))]
	if e.bag_full() or (e.has_oysters() and avatar.position.z > -1.0):
		return _bearing("Shucking bench", 14.0)
	if not e.has_oysters() and e.meat_count > 0:
		return _bearing("Sell dock", 24.0)
	if is_instance_valid(avatar.hovered) and avatar.hovered is OysterPickup and not avatar.holding:
		return "[%s] Rake %s" % [act, Catalog.zone((avatar.hovered as OysterPickup).zone_i).oyster]
	if e.flooded(WorldBuilder.zone_at(avatar.position.x)):
		return "Flooded   ·   [%s] Travel" % Settings.key("menu_map")
	return ""

## Old Gus's table: the bottom prompt names what the felt is waiting for.
## Duck-typed on purpose: the table UI is another lane's work in progress.
func _table_prompt() -> String:
	var leave := "[%s] leave the table" % Settings.key("use")
	var core := "Pick a game, a stake or a card"
	var t: Variant = Counter.table
	if t != null and is_instance_valid(t):
		var gm: Variant = t.get("game")
		if gm != null and is_instance_valid(gm):
			var last: Dictionary = t.get("last")
			if bool(gm.get("busy")):
				match str(t.get("game_id")):
					"blackjack":
						core = "Pick a card to hit"
					"war":
						core = "Surrender or go to war" if bool(gm.get("tied")) else "Pick your play"
					"dice":
						var pt := int(gm.get("point"))
						core = "Roll to hit your point of %d" % pt if pt > 0 else "Roll the dice"
					_:
						core = "Pick your play"
			elif bool(last.get("done", false)):
				core = "Pick a stake to deal again"
	return "%s   ·   %s" % [core, leave]

## Guide the turn back inland without a minimap or a floating world marker.
func _bearing(place: String, local_x: float) -> String:
	var zone := WorldBuilder.zone_at(avatar.global_position.x)
	var target := Vector3(WorldBuilder.zone_x(zone) + local_x, avatar.global_position.y, 6)
	var offset := avatar.to_local(target)
	var angle := atan2(offset.x, -offset.z)
	direction.show()
	direction.heading = angle
	direction.queue_redraw()
	distance_lbl.show()
	distance_lbl.text = "%d m" % ceili(offset.length())
	return place

func _skip_input(e: Empire, dt: float) -> void:
	var held := avatar != null and avatar.input_enabled and not at_table and e.phase in ["work", "prep"] and InputMap.has_action("end_day") and Input.is_action_pressed("end_day")
	if not held:
		skip_hold = 0.0
		return
	if e.phase == "prep":
		skip_hold += dt
		if skip_hold >= SKIP_HOLD:
			skip_hold = 0.0
			Game.start_day()
		return
	if not e.can_skip_day():
		if skip_hold == 0.0:
			Game.skip_day()     # says why not
		skip_hold = 0.001
		return
	skip_hold += dt
	if skip_hold >= SKIP_HOLD:
		skip_hold = 0.0
		Game.skip_day()

func _draw() -> void:
	if tip.visible:
		var foot := Vector2(clampf(tip_point.x, tip.position.x + 20.0, tip.position.x + tip.size.x - 20.0), tip.position.y + tip.size.y - 6.0)
		draw_line(foot, tip_point, Color("d8c7a0"), 2.0, true)
		draw_circle(tip_point, 3.5, Color("d8c7a0"))
	if ledger.visible or not avatar.input_enabled:
		return
	var e := Game.empire
	var s := get_viewport_rect().size
	if pearl_left > 0.0 and belt.visible:
		var bp := belt.get_global_rect()
		draw_string(UiKit.sign_font(), Vector2(bp.end.x - 170.0, bp.position.y - 10.0), pearl_note, HORIZONTAL_ALIGNMENT_RIGHT, 170, UiKit.S, Color(UiKit.CREAM, minf(1.0, pearl_left)))
	# crosshair: a dot, opening into a ring over something you can use
	var c := s * 0.5
	if not shucking:
		if rake_pulse > 0.0:
			_draw_rake(c)
		elif avatar.hovered != null:
			draw_arc(c, 10.0, 0.0, TAU, 28, Color(0, 0, 0, 0.35), 4.0, true)
			draw_arc(c, 10.0, 0.0, TAU, 28, UiKit.CREAM, 2.0, true)
		draw_circle(c, 3.0, Color(0, 0, 0, 0.35))
		draw_circle(c, 2.2, Color(UiKit.CREAM, 0.95))
	if avatar != null and avatar.perfect_flash > 0.0:
		_draw_vignette(s, Color(UiKit.GOLD, 0.15 * avatar.perfect_flash), 70.0 + 40.0 * avatar.perfect_flash)
	if shucking:
		_draw_meter(s, e)

## The timing gauge is dock furniture: a wooden frame with a rope edge, chalk
## ticks, a painted gold sweet spot and a chalk stub that slides. Streak pips
## sit inside the frame under the track; the hint and streak live in bands above.
func _draw_meter(s: Vector2, e: Empire) -> void:
	var c := Vector2(s.x * 0.5, s.y * 0.66)
	var w := 440.0
	var r := Rect2(c.x - w * 0.5, c.y, w, 22)
	var frame := r.grow_individual(10, 8, 10, 30)
	draw_rect(Rect2(frame.position + Vector2(3, 5), frame.size), Color(0, 0, 0, 0.35))
	draw_rect(frame, UiKit.BORDER)
	draw_rect(frame.grow(-1.5), UiKit.ROPE, false, 1.5)
	draw_rect(frame.grow(-4), Color("25312e"))
	draw_line(frame.position + Vector2(4, 4), frame.position + Vector2(frame.size.x - 4, 4), Color(0, 0, 0, 0.3), 2.0)
	var chalk := Color(UiKit.CREAM, 0.55)
	for i in 11:
		var x := r.position.x + w * i / 10.0
		draw_line(Vector2(x, c.y + (14 if i % 5 else 8)), Vector2(x, c.y + 22), chalk, 1.5)
	var gold_w := w * Avatar.PERFECT_WINDOW * 2.0
	var pf := avatar.perfect_flash
	var band := Rect2(c.x - gold_w * 0.5, c.y + 2, gold_w, 18)
	if pf > 0.0 or avatar.meter_perfect():
		draw_rect(band.grow(3.0 + 4.0 * pf), Color(UiKit.GOLD, 0.22 + 0.35 * pf))
	# hand-painted: slightly uneven edges
	draw_colored_polygon(PackedVector2Array([band.position + Vector2(1, 1), band.position + Vector2(band.size.x, -1), band.end + Vector2(-1, 1), band.position + Vector2(-1, band.size.y)]), Color(UiKit.GOLD, 0.82 + 0.18 * pf))
	var mx := r.position.x + w * avatar.meter_value()
	var mc := UiKit.INK if avatar.meter_perfect() else UiKit.CREAM
	if avatar.miss_flash > 0.0:
		mc = mc.lerp(UiKit.RED, avatar.miss_flash)
	draw_line(Vector2(mx + 1, c.y - 6), Vector2(mx - 1, c.y + 28), Color(0, 0, 0, 0.5), 6.0)
	draw_line(Vector2(mx + 1, c.y - 7), Vector2(mx - 1, c.y + 27), mc, 4.0)
	# progress: a chalk line that grows across the bottom rail
	var k := e.shuck_progress()
	if k > 0.0:
		draw_line(Vector2(r.position.x, c.y + 31), Vector2(r.position.x + w * k, c.y + 30), Color(UiKit.CREAM, 0.9), 3.0)
	# The five marks are the beat of the crew rally, inside the frame.
	if not e.crew.is_empty() or e.perfect_streak < Catalog.RALLY_STREAK:
		var lit := e.perfect_streak % Catalog.RALLY_STREAK
		if e.perfect_streak > 0 and lit == 0:
			lit = Catalog.RALLY_STREAK
		for i in Catalog.RALLY_STREAK:
			var point := c + Vector2((i - (Catalog.RALLY_STREAK - 1) * 0.5) * 16.0, 42)
			if i < lit:
				var glow := avatar.perfect_flash if i == lit - 1 else 0.0
				draw_circle(point, 5.0 + glow * 2.0, UiKit.CREAM)
			else:
				draw_arc(point, 4.5, 0, TAU, 16, Color(UiKit.CREAM, 0.35), 1.6, true)
## Soft colored glow around the screen edges (fades to clear toward the middle).
func _draw_vignette(s: Vector2, col: Color, depth: float) -> void:
	var clear := Color(col, 0.0)
	var o := [Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(0, s.y)]
	var i := [Vector2(depth, depth), Vector2(s.x - depth, depth), Vector2(s.x - depth, s.y - depth), Vector2(depth, s.y - depth)]
	for k in 4:
		var n := (k + 1) % 4
		draw_polygon(PackedVector2Array([o[k], o[n], i[n], i[k]]), PackedColorArray([col, col, clear, clear]))
