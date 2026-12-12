extends Control
class_name TitleMenu
## Main menu over a slow pan of the dusk coast: Continue · Load Save · New Game · Settings · Quit.
## Picking a save sets up the session on the Game autoload and emits `started`; main.gd then
## reloads the scene into play. Pages: main / load / settings. Esc goes back a page.

signal started
signal quit_requested

const COL_W := 400.0
const PAGE_W := 660.0

var page := "main"
var holder: VBoxContainer
var arming := -1                # slot whose Delete was clicked once (click again to confirm)
var logo: TextureRect
var tagline: Label
var col_rule: ColorRect
var foot: UiKit.Hint

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	# a soft shade on the left so the menu reads over the world
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.02, 0.05, 0.06, 0.88))
	g.set_color(1, Color(0.02, 0.05, 0.06, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.0, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 900
	add_child(shade)
	var col := UiKit.vbox(6)
	col.custom_minimum_size = Vector2(PAGE_W, 0)
	col.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	col.offset_left = 80
	col.offset_right = 80 + PAGE_W
	col.offset_top = 70
	col.offset_bottom = -50
	add_child(col)
	logo = TextureRect.new()
	logo.texture = load("res://art/wordmark.svg")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(406, 102)
	logo.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(logo)
	tagline = UiKit.label("One rake. One trillion in debt.", UiKit.S, UiKit.SAND)
	col.add_child(tagline)
	col_rule = UiKit.rule(Color(UiKit.SAND, 0.35))
	col_rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col_rule.custom_minimum_size = Vector2(COL_W, 1)
	col.add_child(col_rule)
	col.add_child(UiKit.spacer(0, 18))
	holder = UiKit.vbox(10)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(holder)
	foot = UiKit.Hint.new(UiKit.S, UiKit.MUTED)
	col.add_child(foot)
	Settings.bindings_changed.connect(_refresh_footer)
	show_page("main")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		if page != "main":
			show_page("main")
		get_viewport().set_input_as_handled()

func show_page(p: String) -> void:
	page = p
	arming = -1
	for c in holder.get_children():
		holder.remove_child(c)
		c.queue_free()
	var sub := p == "main"
	logo.custom_minimum_size = Vector2(406, 102) if sub else Vector2(300, 75)
	tagline.visible = sub
	col_rule.visible = sub
	match p:
		"main": _main()
		"load": _load()
		"settings": _settings()
	_refresh_footer()

func _refresh_footer() -> void:
	if foot == null:
		return
	if page == "main":
		foot.show_text("v1.0   ·   Made with Godot")
	else:
		foot.show_text("[%s] Back" % Settings.back_key())

func _big(text: String, cb: Callable, color := UiKit.BTN) -> Button:
	var b := UiKit.button(text, cb, UiKit.S, color)
	b.custom_minimum_size = Vector2(COL_W, 58)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	holder.add_child(b)
	return b

# ------------------------------------------------------------------ pages
func _main() -> void:
	var saves := Game.store.list()
	var cont: Button
	if saves.is_empty():
		cont = _big("Continue", func() -> void: pass)
		cont.disabled = true
	else:
		cont = _big(_continue_text(saves[0]), func() -> void:
			if Game.continue_latest():
				started.emit())
		UiKit.paint_primary(cont)
	cont.name = "Continue"
	# No orphan caption under Continue: the summary lives in the label itself.
	var load_b := _big("Load Save", func() -> void: show_page("load"))
	load_b.name = "Load"
	load_b.disabled = saves.is_empty()
	var new_b := _big("New Game", func() -> void:
		Game.new_game()
		started.emit())
	new_b.name = "New"
	_big("Settings", func() -> void: show_page("settings")).name = "Settings"
	holder.add_child(UiKit.spacer(0, 40))
	_big("Quit", func() -> void: quit_requested.emit(), UiKit.BTN).name = "Quit"

static func _continue_text(s: Dictionary) -> String:
	var stage := "Day %d" % int(s.day)
	if str(s.phase) == "prep" and int(s.day) == 1:
		stage = "Boathouse"
	return "Continue · %s · %s" % [str(s.name), stage]

func _detail(text: String) -> Label:
	var l := UiKit.label(text, UiKit.XS, UiKit.MUTED)
	l.custom_minimum_size = Vector2(COL_W, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func _summary(s: Dictionary) -> String:
	var stage := "Day %d" % int(s.day)
	if str(s.phase) == "prep" and int(s.day) == 1:
		stage = "Boathouse"
	elif str(s.phase) in ["won", "over"]:
		stage = "Loan cleared" if str(s.phase) == "won" else "Run ended"
	return "%s  ·  Run %d  ·  %s" % [str(s.name), int(s.runs), stage]

static func _summary_title(s: Dictionary) -> Label:
	# Row titles stay S bold so the page heading is the only M on the page.
	var l := UiKit.label(str(s.name), UiKit.S, UiKit.CREAM)
	l.add_theme_font_override("font", UiKit.bold())
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	l.clip_text = true
	return l

static func _ago(t: float) -> String:
	if t <= 0.0:
		return "never"
	var d := Time.get_unix_time_from_system() - t
	if d < 60.0:
		return "just now"
	if d < 3600.0:
		return "%dm ago" % maxi(1, int(d / 60.0))
	if d < 172800.0:
		var h := int(d / 3600.0)
		var m := int(fmod(d, 3600.0) / 60.0)
		if m <= 0 or h >= 24:
			return "%dh ago" % h
		return "%dh %02dm ago" % [h, m]
	return "%dd ago" % maxi(2, int(d / 86400.0))

func _page_panel(title_text: String) -> VBoxContainer:
	var p := UiKit.panel(UiKit.PANEL)
	p.custom_minimum_size = Vector2(PAGE_W, 0)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.add_child(p)
	var v := UiKit.vbox(10)
	p.add_child(v)
	v.add_child(UiKit.title(title_text, UiKit.M, UiKit.CREAM))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := UiKit.vbox(8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var back := UiKit.button("Back", func() -> void: show_page("main"), UiKit.S, UiKit.BTN)
	back.custom_minimum_size = Vector2(160, 44)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(back)
	return body

func _load() -> void:
	var body := _page_panel("Load save")
	var scroll := body.get_parent() as ScrollContainer
	var saves := Game.store.list()
	if saves.is_empty():
		body.add_child(UiKit.label("No saves yet.", UiKit.S, UiKit.MUTED))
		return
	var newest := int(saves[0].slot)
	for s in saves:
		var slot := int(s.slot)
		var row := PanelContainer.new()
		var rs := UiKit.style(UiKit.PANEL_LIGHT, UiKit.BORDER.darkened(0.25), 10, 1)
		rs.content_margin_right = 22
		if slot == newest:
			rs.border_width_left = 3
			rs.border_color = UiKit.SAND
		row.add_theme_stylebox_override("panel", rs)
		body.add_child(row)
		var h := UiKit.hbox(12)
		row.add_child(h)
		var info := UiKit.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(info)
		var title_row := UiKit.hbox(8)
		info.add_child(title_row)
		title_row.add_child(_summary_title(s))
		if slot == newest:
			var latest := UiKit.tag("latest", UiKit.SEA_GLASS, UiKit.XS)
			latest.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			title_row.add_child(latest)
		title_row.add_child(UiKit.spacer(0, 0))
		var money_row := UiKit.hbox(8)
		info.add_child(money_row)
		var zone_l := UiKit.label(str(s.zone), UiKit.XS, UiKit.MUTED)
		zone_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		money_row.add_child(zone_l)
		money_row.add_child(UiKit.chip(Num.cash(float(s.cash)), UiKit.GOLD, UiKit.S))
		# One meta line: rank, wins, scrip and relative age.
		info.add_child(UiKit.label("%s · %d wins · %d scrip · %s" % [str(s.rank), int(s.wins), int(s.scrip), _ago(float(s.last_played))], UiKit.XS, UiKit.MUTED))
		var extra := UiKit.vbox(2)
		extra.visible = false
		info.add_child(extra)
		var btns := UiKit.vbox(6)
		btns.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(btns)
		var lb := UiKit.button("Load", func() -> void:
			if Game.load_slot(slot):
				started.emit(), UiKit.S)
		lb.custom_minimum_size = Vector2(140, 40)
		btns.add_child(lb)
		var db := UiKit.button("Delete", func() -> void: pass, UiKit.S)
		UiKit.paint_danger(db, false)
		db.custom_minimum_size = Vector2(170, 36)
		db.visible = false
		db.pressed.connect(func() -> void:
			if arming == slot:
				Game.delete_slot(slot)
				show_page("load" if Game.has_saves() else "main")
			else:
				arming = slot
				UiKit.paint_danger(db, true)
				db.text = "Confirm delete?")
		btns.add_child(db)
		var det := UiKit.link("Details ▸", func() -> void: pass)
		info.add_child(det)
		det.pressed.connect(func() -> void:
			extra.visible = not extra.visible
			db.visible = extra.visible
			if not extra.visible:
				if arming == slot:
					arming = -1
				UiKit.paint_danger(db, false)
				db.text = "Delete"
			det.text = "Details ▾" if extra.visible else "Details ▸"
			if scroll != null:
				scroll.ensure_control_visible(row))
	body.add_child(UiKit.spacer(0, 18))

func _settings() -> void:
	var body := _page_panel("Settings")
	SettingsPage.build(body)
