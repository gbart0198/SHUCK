extends RefCounted
class_name SettingsPage
## The settings rows, shared by the title screen and the pause menu.
## Grouped Audio / Video / Mouse; every change applies and saves immediately (Settings.set_option).

const GROUP_INK := Color("a3c4b2")

static func build(body: VBoxContainer) -> void:
	_section(body, "Audio")
	_slider(body, "Master volume", 0.0, 1.0, 0.05, Settings.volume, "%d%%", 100.0, func(x: float) -> void: Settings.set_option("volume", x))
	var abox := VBoxContainer.new()
	abox.add_theme_constant_override("separation", 8)
	body.add_child(abox)
	_slider(abox, "Music", 0.0, 1.0, 0.05, Settings.music, "%d%%", 100.0, func(x: float) -> void: Settings.set_option("music", x))
	_slider(abox, "Waves", 0.0, 1.0, 0.05, Settings.surf, "%d%%", 100.0, func(x: float) -> void: Settings.set_option("surf", x))
	_slider(abox, "Sound effects", 0.0, 1.0, 0.05, Settings.effects, "%d%%", 100.0, func(x: float) -> void: Settings.set_option("effects", x))
	_more(body, abox, "more audio")
	_section(body, "Video")
	_check(body, "Fullscreen", Settings.fullscreen, func(on: bool) -> void: Settings.set_option("fullscreen", on))
	_slider(body, "Field of view", 55.0, 110.0, 1.0, Settings.fov, "%d", 1.0, func(x: float) -> void: Settings.set_option("fov", x))
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	body.add_child(vbox)
	vbox.add_child(UiKit.tag("Performance", GROUP_INK, UiKit.XS))
	_check(vbox, "VSync", Settings.vsync, func(on: bool) -> void: Settings.set_option("vsync", on))
	_slider(vbox, "Frame limit", 30, 240, 30, Settings.frame_limit, "%d", 1.0, func(x: float) -> void: Settings.set_option("frame_limit", int(x)))
	_slider(vbox, "3D resolution", 0.6, 1.0, 0.05, Settings.render_scale, "%d%%", 100.0, func(x: float) -> void: Settings.set_option("render_scale", x))
	_check(vbox, "Smooth edges", Settings.antialiasing, func(on: bool) -> void: Settings.set_option("antialiasing", on))
	vbox.add_child(UiKit.tag("Feel", GROUP_INK, UiKit.XS))
	_check(vbox, "Bob, shake & zoom", Settings.head_bob, func(on: bool) -> void: Settings.set_option("head_bob", on))
	_more(body, vbox, "more video")
	_section(body, "Mouse")
	_slider(body, "Sensitivity", 0.1, 4.0, 0.05, Settings.sensitivity, "%.2f", 1.0, func(x: float) -> void: Settings.set_option("sensitivity", x))
	_check(body, "Invert mouse Y", Settings.invert_y, func(on: bool) -> void: Settings.set_option("invert_y", on))

## One-click disclosure for the less-touched rows, pinned at the bottom of its group
## so it never sits between two rows. The box exists from the start
## so every option still applies and saves the same way.
static func _more(body: VBoxContainer, box: VBoxContainer, text: String) -> void:
	box.visible = false
	# Move the box just above the link so the link closes the group.
	body.remove_child(box)
	body.add_child(box)
	var link_text := "Show " + text + " ▸"
	var b := UiKit.link(link_text, func() -> void: pass)
	body.add_child(b)
	b.pressed.connect(func() -> void:
		box.visible = not box.visible
		b.text = ("Hide " + text + " ▾") if box.visible else ("Show " + text + " ▸"))

static func _section(body: VBoxContainer, text: String) -> void:
	body.add_child(UiKit.spacer(0, 4))
	body.add_child(UiKit.rule(Color(UiKit.CREAM, 0.18)))
	body.add_child(UiKit.tag(text, GROUP_INK, UiKit.XS))

static func _slider(body: VBoxContainer, label_text: String, min_v: float, max_v: float, step_v: float, value: float, fmt: String, show_mult: float, on_change: Callable) -> void:
	var row := UiKit.hbox(12)
	var l := UiKit.label(label_text, UiKit.S)
	l.custom_minimum_size = Vector2(220, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step_v
	s.value = value
	s.focus_mode = Control.FOCUS_NONE
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size = Vector2(300, 28)
	row.add_child(s)
	var v := UiKit.label(_fmt(fmt, value * show_mult), UiKit.S, UiKit.CREAM)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.custom_minimum_size = Vector2(70, 0)
	row.add_child(v)
	s.value_changed.connect(func(x: float) -> void:
		v.text = _fmt(fmt, x * show_mult)
		on_change.call(x))
	body.add_child(row)

static func _fmt(fmt: String, x: float) -> String:
	return fmt % (int(round(x)) if fmt.contains("%d") else x)

static func _check(body: VBoxContainer, label_text: String, value: bool, on_change: Callable) -> void:
	# an On / Off pill (the stock checkbox is invisible on dark panels when unticked)
	var row := UiKit.hbox(12)
	var l := UiKit.label(label_text, UiKit.S)
	l.custom_minimum_size = Vector2(220, 0)
	row.add_child(l)
	var b := Button.new()
	b.toggle_mode = true
	b.button_pressed = value
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(84, 34)
	b.add_theme_font_override("font", UiKit.bold())
	b.add_theme_font_size_override("font_size", UiKit.XS)
	var paint := func(on: bool) -> void:
		b.text = "On" if on else "Off"
		if on:
			UiKit.paint_flat(b, Color("3f5b4e"), Color("3f5b4e"), Color("eff3e8"), 2)
		else:
			UiKit.paint_flat(b, Color(0, 0, 0, 0), Color("7a6141"), Color("cfc4ac"), 1)
		# toggle buttons show their "pressed" box while on; keep it the same as normal
		b.add_theme_stylebox_override("pressed", b.get_theme_stylebox("normal"))
		b.add_theme_stylebox_override("hover_pressed", b.get_theme_stylebox("hover"))
	paint.call(value)
	b.toggled.connect(func(on: bool) -> void:
		paint.call(on)
		Sfx.play("click", -12.0)
		on_change.call(on))
	row.add_child(b)
	body.add_child(row)
