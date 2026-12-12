extends Control
class_name PauseMenu
## Esc menu. Pauses the world. Pages: main, How to Play, Controls (rebind), Settings.

signal resumed
signal quit_requested
signal main_menu_requested
signal tutorial_replay
signal tutorial_skip

var page := "main"
var body: VBoxContainer
var title_lbl: Label
var device_view := ""          # Controls page: "kb" or "pad"
var pad_pick := 1
var waiting_for := "":        # action being rebound; the pad cursor stands down meanwhile
	set(v):
		waiting_for = v
		PadCursor.suspended = v != ""
var wait_btn: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.04, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var win := UiKit.panel()
	win.custom_minimum_size = Vector2(760, 640)
	UiKit.anchor(win, Control.PRESET_CENTER, Vector2(-380, -320))
	add_child(win)
	var v := UiKit.vbox(12)
	win.add_child(v)
	title_lbl = UiKit.title("Paused", UiKit.L, UiKit.CREAM)
	v.add_child(title_lbl)
	v.add_child(UiKit.rule(Color(UiKit.SAND, 0.3)))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	body = UiKit.vbox(8)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	show_page("main")

func _input(event: InputEvent) -> void:
	if waiting_for != "":
		if event is InputEventMouseMotion:
			return
		var start := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_START
		if start or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE):
			waiting_for = ""
			show_page("controls")
			get_viewport().set_input_as_handled()
			return
		if (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo) or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed) or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed) or event is InputEventJoypadMotion:
			var from_pad := event is InputEventJoypadButton or event is InputEventJoypadMotion
			if from_pad == (device_view == "pad") and Settings.encode(event) != "":
				Settings.rebind(waiting_for, event)
				Sfx.play("coin", -10.0)
				waiting_for = ""
				get_viewport().set_input_as_handled()
				call_deferred("show_page", "controls")
		return
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if page == "main":
			resumed.emit()
		else:
			show_page("main")

func _clear() -> void:
	for c in body.get_children():
		c.queue_free()

func _btn(text: String, cb: Callable, color := UiKit.ORANGE) -> Button:
	var b := UiKit.button(text, cb, UiKit.S, color)
	b.custom_minimum_size = Vector2(0, 52)
	body.add_child(b)
	return b

func show_page(p: String) -> void:
	page = p
	_clear()
	match p:
		"main": _main()
		"howto": _howto()
		"controls": _controls()
		"settings": _settings()

func _main() -> void:
	title_lbl.text = "Paused"
	_btn("Resume", func() -> void: resumed.emit(), UiKit.GREEN)
	_btn("How to play", func() -> void: show_page("howto"), UiKit.BLUE)
	_btn("Controls", func() -> void: show_page("controls"), UiKit.BLUE)
	_btn("Settings", func() -> void: show_page("settings"), UiKit.BLUE)
	if Settings.tutorial_done:
		_btn("Replay tutorial", func() -> void:
			tutorial_replay.emit()
			resumed.emit(), UiKit.BLUE)
	else:
		_btn("Skip tutorial", func() -> void:
			tutorial_skip.emit()
			show_page("main"), UiKit.BLUE)
	body.add_child(UiKit.spacer(0, 10))
	_btn("Save and return to main menu", func() -> void: main_menu_requested.emit(), UiKit.BTN)
	_btn("Save and quit", func() -> void: quit_requested.emit(), UiKit.BTN)
	var hint := UiKit.Hint.new(UiKit.S, UiKit.MUTED)
	hint.show_text("[%s] Resume   ·   The game saves itself every 20 seconds" % Settings.pause_key())
	body.add_child(hint)

func _howto() -> void:
	title_lbl.text = "How to play"
	var k := func(a: String) -> String: return Settings.key(a)
	var share := str(int(round(Catalog.SHARK_SHARE * 100.0)))
	_howto_section("The loop", """1. Rake: walk onto the mudflat, aim at an oyster and press %s. Hold to keep raking.
2. Shuck: at a SHUCK bench press %s on the gold band for a PERFECT.
3. Sell: step on a SELL dock. Your meat plus crew crates turn to cash.""" % [k.call("interact"), k.call("interact")], true)
	_howto_section("The shark", """Sell 40 hand-shucked meat for a tip worth half tonight's payment. Five PERFECTs in a row boost crew speed by 50%% for 30 seconds.
The shark takes the daily minimum or %s%% of your best sales day, whichever is higher. Weddings add 35%%. Once covered, hold %s to finish early. Miss a payment and the run ends.
Even on a losing day, sales and kitchen orders earn scrip. Paying the shark and opening more beaches earn extra. Old Gus only takes bets in cash.""" % [share, k.call("end_day")], false)
	_howto_section("Before a run", """Pick a free charter for this run. At the stalls, point and press %s to spend scrip on tools, training, robotics and Golden Shells. Train future hires at the Hiring Hall figurines. Hatch pets with pearls. These upgrades stay with your save.
Press %s to step up or back. Hold %s to launch, or press %s for the clipboard.""" % [k.call("interact"), k.call("use"), k.call("end_day"), k.call("ledger")], false)
	_howto_section("During a run", """At dawn, spend cash on hires (hold %s for several), gates, pizza, repairs or the loan. Crew placement is free. Retire at dawn to return to the Boathouse early. Cash, crew and gates reset each run.
Hold %s to start the day, or press %s for the clipboard.
Map (%s): travel to open coasts.""" % [k.call("interact"), k.call("end_day"), k.call("ledger"), k.call("menu_map")], false)
	_howto_section("Moving", """Walk %s / %s / %s / %s   ·   Sprint %s   ·   Jump %s   ·   Use %s
Hold %s for the ledger (run, scrip, charter, debt).""" % [k.call("move_forward"), k.call("move_left"), k.call("move_back"), k.call("move_right"), k.call("sprint"), k.call("jump"), k.call("use"), k.call("ledger")], false)
	_btn("Back", func() -> void: show_page("main"))

## Collapsible help block: header names the topic, one click reveals the details.
func _howto_section(title: String, text: String, open: bool) -> void:
	var state := {"open": open}
	var head := UiKit.button("", func() -> void: pass, UiKit.S, UiKit.BLUE)
	head.custom_minimum_size = Vector2(0, 48)
	body.add_child(head)
	var detail := UiKit.label(text, UiKit.S, UiKit.CREAM)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size = Vector2(700, 0)
	body.add_child(detail)
	var paint := func() -> void:
		head.text = ("▾  " if state.open else "▸  ") + title
		detail.visible = state.open
	head.pressed.connect(func() -> void:
		state.open = not state.open
		paint.call())
	paint.call()
func _controls() -> void:
	title_lbl.text = "Controls"
	var pads := Input.get_connected_joypads()
	if device_view == "":
		device_view = "pad" if Settings.pad_active else "kb"
	var top := UiKit.hbox(12)
	body.add_child(top)
	var dl := UiKit.label("Showing", UiKit.S, UiKit.SAND)
	dl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(dl)
	var pick := OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	UiKit.paint(pick, UiKit.BTN)
	pick.add_theme_font_override("font", UiKit.bold())
	pick.add_theme_font_size_override("font_size", UiKit.S)
	pick.custom_minimum_size = Vector2(380, 44)
	pick.add_item("Keyboard & mouse", 0)
	if pads.is_empty():
		pick.add_item("Controller (none connected)", 1)
	for i in pads.size():
		var n := Input.get_joy_name(pads[i])
		pick.add_item(n if n != "" else "Controller %d" % (i + 1), i + 1)
	pick.select(0 if device_view == "kb" else clampi(pad_pick, 1, pick.item_count - 1))
	pick.item_selected.connect(func(i: int) -> void:
		device_view = "kb" if i == 0 else "pad"
		pad_pick = maxi(i, 1)
		if i > 0 and not pads.is_empty():
			Settings.pad_family = Settings.family_of(pads[i - 1])
		Sfx.play("click", -10.0)
		show_page.call_deferred("controls"))
	top.add_child(pick)
	var pad := device_view == "pad"
	var help := UiKit.label("Pick a binding, then press a button, trigger or stick direction. Start cancels." if pad else "Pick a binding, then press a key or mouse button. Esc cancels.", UiKit.S, UiKit.MUTED)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x = 640
	body.add_child(help)
	# Most-used groups stay open; menus/day waits one click away.
	var groups: Array = [
		["Moving", ["move_forward", "move_back", "move_left", "move_right", "sprint", "jump"], true],
		["Work", ["interact", "use"], true],
		["Menus & day", ["menu_map", "ledger", "end_day"], false],
	]
	for g in groups:
		var gtitle := str(g[0])
		var gids: Array = g[1]
		var gstate := {"open": bool(g[2])}
		var ghead := UiKit.button("", func() -> void: pass, UiKit.S, UiKit.BTN)
		ghead.custom_minimum_size = Vector2(0, 40)
		body.add_child(ghead)
		var gbox := UiKit.vbox(8)
		body.add_child(gbox)
		var gpaint := func() -> void:
			ghead.text = ("▾  " if gstate.open else "▸  ") + gtitle
			gbox.visible = gstate.open
		ghead.pressed.connect(func() -> void:
			gstate.open = not gstate.open
			gpaint.call())
		for a in Settings.ACTIONS:
			var id := str(a.id)
			if not gids.has(id):
				continue
			var codes: Array = (Settings.bindings.get(id, []) as Array).filter(func(c: Variant) -> bool: return Settings.is_pad(c) == pad)
			var row := UiKit.hbox(12)
			var name := UiKit.label(str(a.label), UiKit.S)
			name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name)
			var label := " / ".join(codes.map(func(c: Variant) -> String: return Settings.code_name(str(c)))) if not codes.is_empty() else "unbound"
			var b := UiKit.button(label, func() -> void: pass, UiKit.S, UiKit.BLUE)
			b.custom_minimum_size = Vector2(240, 44)
			if pad and not codes.is_empty():
				b.icon = load(Settings.glyph_of(str(codes[0])))
				b.add_theme_constant_override("icon_max_width", 32)
			b.pressed.connect(func() -> void:
				waiting_for = id
				wait_btn = b
				b.icon = null
				b.text = "press a button..." if pad else "press a key...")
			row.add_child(b)
			gbox.add_child(row)
		gpaint.call()
	var fixed := UiKit.hbox(10)
	body.add_child(fixed)
	if pad:
		for f in [["rs", "Look around"], ["options" if Settings.pad_family == "ps" else "start", "Pause"], ["ls", "Menus: stick moves the pointer"]]:
			fixed.add_child(UiKit.glyph_icon("res://art/pad/%s/%s.svg" % [Settings.pad_family, f[0]], 32))
			fixed.add_child(UiKit.label(str(f[1]), UiKit.S, UiKit.MUTED))
		var ab := UiKit.hbox(10)
		body.add_child(ab)
		for f in [[0, "Click"], [1, "Back"]]:
			ab.add_child(UiKit.glyph_icon(Settings.glyph_of("j:%d" % f[0]), 32))
			ab.add_child(UiKit.label(str(f[1]) + " in menus", UiKit.S, UiKit.MUTED))
	else:
		fixed.add_child(UiKit.name_icon("Esc", 32))
		fixed.add_child(UiKit.label("Pause (fixed)", UiKit.S, UiKit.MUTED))
	var h := UiKit.hbox(8)
	body.add_child(h)
	var reset := UiKit.button("Reset to defaults", func() -> void:
		Settings.reset_bindings()
		show_page("controls"), UiKit.S, UiKit.RED)
	reset.custom_minimum_size = Vector2(0, 44)
	h.add_child(reset)
	var back := UiKit.button("Back", func() -> void: show_page("main"), UiKit.S)
	back.custom_minimum_size = Vector2(160, 44)
	h.add_child(back)
func _settings() -> void:
	title_lbl.text = "Settings"
	SettingsPage.build(body)
	body.add_child(UiKit.spacer(0, 6))
	_btn("Back", func() -> void: show_page("main"))

func _exit_tree() -> void:
	PadCursor.suspended = false
