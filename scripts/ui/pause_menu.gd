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
	title_lbl = UiKit.title("Paused", 48, UiKit.CREAM)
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
	var b := UiKit.button(text, cb, 22, color)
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
	var hint := UiKit.Hint.new(22, UiKit.MUTED)
	hint.show_text("[%s] Resume   ·   The game saves itself every 20 seconds" % Settings.pause_key())
	body.add_child(hint)

func _howto() -> void:
	title_lbl.text = "How to play"
	var k := func(a: String) -> String: return Settings.key(a)
	var text := """THE LOOP
1. Rake: walk onto the mudflat, aim at an oyster and press %s. Hold to keep raking.
2. Shuck: stand at a SHUCK shack's bench and press %s on the gold band for a PERFECT.
3. Sell: walk onto a SELL dock. Your meat, and anything in the crew's Meat Crate, turns into cash.

THE SHARK
Sell 40 hand-shucked meat for a tip worth half tonight's payment. Every five PERFECT hits give the whole crew +50%% speed for 30 seconds.
The shark takes the higher of the daily minimum or 12%% of your best sales day. Weddings add 35%%. Once covered, hold %s to finish early. Come up short and the run ends; pets, pearls and shells survive.
Want to risk the take? Sit with Old Gus at HQ and pick a game off his table.

DAWN
The clock waits while you shop. Walk up to the stalls at HQ and look at what's on the counters: tools at Tackle & Tools, crew and robots at the Hiring Hall, clams at the Hatchery, the Golden Shell at the Pearl Merchant. Press %s to buy (%s trains crew). Buy gates at the gate itself. Hold %s to start the day, or press %s for your IOU and crew placement.
Map (%s): travel to any coast you've opened.

MOVING
Walk %s / %s / %s / %s   ·   Sprint %s   ·   Jump %s   ·   Use %s
Hold %s for the ledger. Change bindings under Controls.""" % [
		k.call("interact"), k.call("interact"), k.call("end_day"), k.call("interact"), k.call("use"), k.call("end_day"), k.call("ledger"), k.call("menu_map"),
		k.call("move_forward"), k.call("move_left"), k.call("move_back"), k.call("move_right"), k.call("sprint"), k.call("jump"), k.call("use"), k.call("ledger")]
	var l := UiKit.note(text, 24, UiKit.CREAM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(700, 0)
	body.add_child(l)
	_btn("Back", func() -> void: show_page("main"))
func _controls() -> void:
	title_lbl.text = "Controls"
	var pads := Input.get_connected_joypads()
	if device_view == "":
		device_view = "pad" if Settings.pad_active else "kb"
	var top := UiKit.hbox(12)
	body.add_child(top)
	var dl := UiKit.note("Showing", 26, UiKit.SAND)
	dl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(dl)
	var pick := OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	UiKit.paint(pick, UiKit.BTN)
	pick.add_theme_font_override("font", UiKit.sign_font())
	pick.add_theme_font_size_override("font_size", 20)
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
	var help := UiKit.note("Pick a binding, then press a button, trigger or stick direction. Start cancels." if pad else "Pick a binding, then press a key or mouse button. Esc cancels.", 24, UiKit.MUTED)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.x = 640
	body.add_child(help)
	for a in Settings.ACTIONS:
		var id := str(a.id)
		var codes: Array = (Settings.bindings.get(id, []) as Array).filter(func(c: Variant) -> bool: return Settings.is_pad(c) == pad)
		var row := UiKit.hbox(12)
		var name := UiKit.label(str(a.label), 18)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name)
		var label := " / ".join(codes.map(func(c: Variant) -> String: return Settings.code_name(str(c)))) if not codes.is_empty() else "unbound"
		var b := UiKit.button(label, func() -> void: pass, 18, UiKit.BLUE)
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
		body.add_child(row)
	var fixed := UiKit.hbox(10)
	body.add_child(fixed)
	if pad:
		for f in [["rs", "Look around"], ["options" if Settings.pad_family == "ps" else "start", "Pause"], ["ls", "Menus: stick moves the pointer"]]:
			fixed.add_child(UiKit.glyph_icon("res://art/pad/%s/%s.svg" % [Settings.pad_family, f[0]], 32))
			fixed.add_child(UiKit.note(str(f[1]), 23, UiKit.MUTED))
		var ab := UiKit.hbox(10)
		body.add_child(ab)
		for f in [[0, "Click"], [1, "Back"]]:
			ab.add_child(UiKit.glyph_icon(Settings.glyph_of("j:%d" % f[0]), 32))
			ab.add_child(UiKit.note(str(f[1]) + " in menus", 23, UiKit.MUTED))
	else:
		fixed.add_child(UiKit.name_icon("Esc", 32))
		fixed.add_child(UiKit.note("Pause (fixed)", 23, UiKit.MUTED))
	var h := UiKit.hbox(8)
	body.add_child(h)
	var reset := UiKit.button("Reset to defaults", func() -> void:
		Settings.reset_bindings()
		show_page("controls"), 18, UiKit.RED)
	reset.custom_minimum_size = Vector2(0, 44)
	h.add_child(reset)
	var back := UiKit.button("Back", func() -> void: show_page("main"), 18)
	back.custom_minimum_size = Vector2(160, 44)
	h.add_child(back)
func _settings() -> void:
	title_lbl.text = "Settings"
	SettingsPage.build(body)
	body.add_child(UiKit.spacer(0, 6))
	_btn("Back", func() -> void: show_page("main"))

func _exit_tree() -> void:
	PadCursor.suspended = false
