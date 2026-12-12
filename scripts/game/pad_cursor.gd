extends Node
## Autoload "PadCursor": drives every mouse-built screen from a gamepad. Whenever the mouse is
## free (title, dawn, booths, Old Gus, report, pause) a stick moves the pointer, A clicks, B goes
## back (Esc), the right stick scrolls. Start is Esc everywhere. Nothing happens without a pad.

const SPEED := 1250.0           # px/s at full tilt, at the 1600×900 design size
const SCROLL_EVERY := 0.07
const SYNTH := 77               # device id on events we make, so Settings keeps the pad prompts

var suspended := false          # the Controls page is capturing a binding
var _scroll_t := 0.0
var _a_down := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func free_mouse() -> bool:
	return Input.mouse_mode != Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if suspended:
		return
	if event is InputEventJoypadButton:
		var b := event as InputEventJoypadButton
		if b.button_index == JOY_BUTTON_START:
			if b.pressed:
				_key(KEY_ESCAPE)
			get_viewport().set_input_as_handled()
			return
		if not free_mouse():
			return
		match b.button_index:
			JOY_BUTTON_A:
				if b.pressed != _a_down:
					_a_down = b.pressed
					_click(b.pressed)
				get_viewport().set_input_as_handled()
			JOY_BUTTON_B:
				if b.pressed:
					_key(KEY_ESCAPE)
				get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	if suspended or not free_mouse() or Input.get_connected_joypads().is_empty():
		return
	var v := Input.get_vector("pad_cursor_left", "pad_cursor_right", "pad_cursor_up", "pad_cursor_down", 0.18)
	if v.length() > 0.0:
		var vp := get_viewport()
		var scale := vp.get_visible_rect().size.x / 1600.0
		var speed := SPEED * scale * pow(v.length(), 1.7)
		# ease off over anything clickable so buttons are easy to land on
		if vp.gui_get_hovered_control() is BaseButton:
			speed *= 0.5
		var to := vp.get_mouse_position() + v.normalized() * speed * dt
		var r := vp.get_visible_rect()
		vp.warp_mouse(Vector2(clampf(to.x, 0, r.size.x - 1), clampf(to.y, 0, r.size.y - 1)))
	_scroll_t -= dt
	var s := Input.get_axis("look_up", "look_down")
	if absf(s) > 0.5 and _scroll_t <= 0.0:
		_scroll_t = SCROLL_EVERY / absf(s)
		_wheel(MOUSE_BUTTON_WHEEL_DOWN if s > 0.0 else MOUSE_BUTTON_WHEEL_UP)

func _click(pressed: bool) -> void:
	var m := InputEventMouseButton.new()
	m.button_index = MOUSE_BUTTON_LEFT
	m.device = SYNTH
	m.pressed = pressed
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	m.position = get_viewport().get_mouse_position()
	m.global_position = m.position
	Input.parse_input_event(m)

func _wheel(button: MouseButton) -> void:
	for pressed in [true, false]:
		var m := InputEventMouseButton.new()
		m.button_index = button
		m.device = SYNTH
		m.pressed = pressed
		m.factor = 1.0
		m.position = get_viewport().get_mouse_position()
		m.global_position = m.position
		Input.parse_input_event(m)

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.physical_keycode = code
		k.keycode = code
		k.device = SYNTH
		k.pressed = pressed
		Input.parse_input_event(k)