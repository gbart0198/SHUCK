extends Node
## Autoload "Settings": key bindings, mouse/FOV/audio options, tutorial progress.
## Stored in user://settings.json, separate from the empire save so a wipe keeps your controls.

signal changed
signal bindings_changed

const PATH := "user://settings.json"

## Rebindable actions, in the order the Controls page lists them.
const ACTIONS: Array[Dictionary] = [
	{"id": "move_forward", "label": "Move forward"},
	{"id": "move_back", "label": "Move back"},
	{"id": "move_left", "label": "Move left"},
	{"id": "move_right", "label": "Move right"},
	{"id": "sprint", "label": "Sprint"},
	{"id": "jump", "label": "Jump"},
	{"id": "interact", "label": "Rake / stab / buy"},
	{"id": "use", "label": "Use booth"},
	{"id": "menu_map", "label": "Open Map"},
	{"id": "ledger", "label": "Ledger (hold)"},
	{"id": "end_day", "label": "Call it a day (hold)"},
]

## Defaults: "k:<physical keycode>", "m:<mouse button>", "j:<joypad button>", "a:<axis>:<±1>".
## Pad layout (Xbox names): LS move, RS look, RT rake/stab, A jump, X use, L3 sprint,
## D-pad ↑ map, View = ledger (hold), Y = call it a day (hold), Start = pause.
const DEFAULTS := {
	"move_forward": ["k:%d" % KEY_W, "k:%d" % KEY_UP, "a:%d:-1" % JOY_AXIS_LEFT_Y],
	"move_back": ["k:%d" % KEY_S, "k:%d" % KEY_DOWN, "a:%d:1" % JOY_AXIS_LEFT_Y],
	"move_left": ["k:%d" % KEY_A, "k:%d" % KEY_LEFT, "a:%d:-1" % JOY_AXIS_LEFT_X],
	"move_right": ["k:%d" % KEY_D, "k:%d" % KEY_RIGHT, "a:%d:1" % JOY_AXIS_LEFT_X],
	"sprint": ["k:%d" % KEY_SHIFT, "j:%d" % JOY_BUTTON_LEFT_STICK],
	"jump": ["k:%d" % KEY_SPACE, "j:%d" % JOY_BUTTON_A],
	"interact": ["m:%d" % MOUSE_BUTTON_LEFT, "a:%d:1" % JOY_AXIS_TRIGGER_RIGHT],
	"use": ["k:%d" % KEY_E, "j:%d" % JOY_BUTTON_X],
	"menu_map": ["k:%d" % KEY_M, "j:%d" % JOY_BUTTON_DPAD_UP],
	"ledger": ["k:%d" % KEY_TAB, "j:%d" % JOY_BUTTON_BACK],
	"end_day": ["k:%d" % KEY_N, "j:%d" % JOY_BUTTON_Y],
}

## Fixed pad actions (not rebindable): right-stick look and the menu cursor.
const FIXED := {
	"look_left": ["a:%d:-1" % JOY_AXIS_RIGHT_X], "look_right": ["a:%d:1" % JOY_AXIS_RIGHT_X],
	"look_up": ["a:%d:-1" % JOY_AXIS_RIGHT_Y], "look_down": ["a:%d:1" % JOY_AXIS_RIGHT_Y],
	"pad_cursor_left": ["a:%d:-1" % JOY_AXIS_LEFT_X, "j:%d" % JOY_BUTTON_DPAD_LEFT],
	"pad_cursor_right": ["a:%d:1" % JOY_AXIS_LEFT_X, "j:%d" % JOY_BUTTON_DPAD_RIGHT],
	"pad_cursor_up": ["a:%d:-1" % JOY_AXIS_LEFT_Y, "j:%d" % JOY_BUTTON_DPAD_UP],
	"pad_cursor_down": ["a:%d:1" % JOY_AXIS_LEFT_Y, "j:%d" % JOY_BUTTON_DPAD_DOWN],
}
const PAD_BUTTONS := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "View", 5: "Guide", 6: "Start", 7: "L3", 8: "R3", 9: "LB", 10: "RB",
	11: "D-pad ↑", 12: "D-pad ↓", 13: "D-pad ←", 14: "D-pad →"}

const PS_BUTTONS := {0: "Cross", 1: "Circle", 2: "Square", 3: "Triangle", 4: "Share", 5: "PS", 6: "Options", 7: "L3", 8: "R3", 9: "L1", 10: "R1",
	11: "D-pad ↑", 12: "D-pad ↓", 13: "D-pad ←", 14: "D-pad →"}
const GLYPHS := {
	"xbox": {0: "a", 1: "b", 2: "x", 3: "y", 4: "view", 6: "start", 7: "l3", 8: "r3", 9: "lb", 10: "rb", 11: "dpad_up", 12: "dpad_down", 13: "dpad_left", 14: "dpad_right"},
	"ps": {0: "cross", 1: "circle", 2: "square", 3: "triangle", 4: "share", 6: "options", 7: "l3", 8: "r3", 9: "l1", 10: "r1", 11: "dpad_up", 12: "dpad_down", 13: "dpad_left", 14: "dpad_right"},
}

## True while the last thing touched was a gamepad: prompts show pad buttons.
var pad_active := false
## "xbox" or "ps": which button art and names to show (from the pad's reported name).
static var pad_family := "xbox"

var bindings: Dictionary = {}
var sensitivity := 1.0
var fov := 75.0
var invert_y := false
var head_bob := true
var volume := 0.8
var music := 0.55
var surf := 0.55
var effects := 0.85
var render_scale := 1.0
var antialiasing := true
var frame_limit := 120
var fullscreen := false
var vsync := true
var tutorial_done := false
var tutorial_step := 0
var persist := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.is_debug_build() and ("--fresh" in OS.get_cmdline_user_args() or "--integration" in OS.get_cmdline_user_args()):
		persist = false
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		pad_family = family_of(pads[0])
	Input.joy_connection_changed.connect(func(device: int, connected: bool) -> void:
		if connected:
			pad_family = family_of(device)
		bindings_changed.emit())
	reset_bindings(false)
	if persist:
		_load()
	apply()

func _load() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return
	sensitivity = clampf(float(d.get("sensitivity", sensitivity)), 0.1, 4.0)
	fov = clampf(float(d.get("fov", fov)), 55.0, 110.0)
	invert_y = bool(d.get("invert_y", invert_y))
	head_bob = bool(d.get("head_bob", head_bob))
	volume = clampf(float(d.get("volume", volume)), 0.0, 1.0)
	music = clampf(float(d.get("music", music)), 0.0, 1.0)
	surf = clampf(float(d.get("surf", surf)), 0.0, 1.0)
	effects = clampf(float(d.get("effects", effects)), 0.0, 1.0)
	render_scale = clampf(float(d.get("render_scale", render_scale)), 0.6, 1.0)
	antialiasing = bool(d.get("antialiasing", antialiasing))
	frame_limit = clampi(int(d.get("frame_limit", frame_limit)), 30, 240)
	fullscreen = bool(d.get("fullscreen", fullscreen))
	vsync = bool(d.get("vsync", vsync))
	tutorial_done = bool(d.get("tutorial_done", false))
	tutorial_step = int(d.get("tutorial_step", 0))
	var b: Variant = d.get("bindings", {})
	if typeof(b) == TYPE_DICTIONARY:
		for a in DEFAULTS.keys():
			if b.has(a) and typeof(b[a]) == TYPE_ARRAY:
				var saved: Array = Array(b[a]).map(func(x: Variant) -> String: return str(x))
				if not saved.any(is_pad):
					saved.append_array((DEFAULTS[a] as Array).filter(is_pad))
				bindings[a] = saved

func save() -> void:
	if not persist:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"sensitivity": sensitivity, "fov": fov, "invert_y": invert_y, "head_bob": head_bob,
		"music": music, "surf": surf, "effects": effects,
		"render_scale": render_scale, "antialiasing": antialiasing, "frame_limit": frame_limit,
		"volume": volume, "fullscreen": fullscreen, "vsync": vsync, "tutorial_done": tutorial_done, "tutorial_step": tutorial_step,
		"bindings": bindings,
	}, "\t"))
	f.close()

## Push bindings into the InputMap and volume onto the master bus.
func apply() -> void:
	var all := bindings.duplicate()
	all.merge(FIXED)
	for a in all.keys():
		if not InputMap.has_action(a):
			InputMap.add_action(a, 0.5)
		InputMap.action_set_deadzone(a, 0.5 if a in ["interact", "jump", "sprint", "use", "ledger", "end_day"] or a.begins_with("menu_") else 0.2)
		InputMap.action_erase_events(a)
		for code in all.get(a, []):
			var ev := decode(str(code))
			if ev != null:
				InputMap.action_add_event(a, ev)
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))
	AudioServer.set_bus_mute(bus, volume <= 0.001)
	if DisplayServer.get_name() != "headless":
		Engine.max_fps = frame_limit
		get_viewport().scaling_3d_scale = render_scale
		get_viewport().msaa_3d = Viewport.MSAA_2X if antialiasing else Viewport.MSAA_DISABLED
	_apply_window()
	changed.emit()

## Fullscreen + vsync. Skipped headless and for screenshot runs (they need a plain window).
func _apply_window() -> void:
	if DisplayServer.get_name() == "headless" or (OS.is_debug_build() and "--shot=" in " ".join(OS.get_cmdline_user_args())):
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	var now := DisplayServer.window_get_mode()
	var is_full := now == DisplayServer.WINDOW_MODE_FULLSCREEN or now == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if is_full != fullscreen:
		DisplayServer.window_set_mode(want)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

func reset_bindings(apply_now := true) -> void:
	bindings = {}
	for a in DEFAULTS.keys():
		bindings[a] = (DEFAULTS[a] as Array).duplicate()
	if apply_now:
		apply()
		save()
		bindings_changed.emit()

## Replace the primary binding of `action`. If another action used that input it loses it.
func rebind(action: String, ev: InputEvent) -> void:
	var code := encode(ev)
	if code == "" or not DEFAULTS.has(action):
		return
	for a in bindings.keys():
		if a != action:
			bindings[a] = (bindings[a] as Array).filter(func(c: String) -> bool: return c != code)
	var list: Array = (bindings.get(action, []) as Array).filter(func(c: String) -> bool: return c != code)
	var slot := -1
	for i in list.size():
		if is_pad(list[i]) == is_pad(code):
			slot = i
			break
	if slot < 0:
		list.append(code)
	else:
		list[slot] = code
	bindings[action] = list
	apply()
	save()
	bindings_changed.emit()

static func encode(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k := ev as InputEventKey
		var code := k.physical_keycode if k.physical_keycode != 0 else k.keycode
		if code == KEY_ESCAPE or code == 0:
			return ""
		return "k:%d" % code
	if ev is InputEventMouseButton:
		var m := ev as InputEventMouseButton
		if m.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return ""
		return "m:%d" % m.button_index
	if ev is InputEventJoypadButton:
		var j := ev as InputEventJoypadButton
		if j.button_index in [JOY_BUTTON_START, JOY_BUTTON_GUIDE]:
			return ""
		return "j:%d" % j.button_index
	if ev is InputEventJoypadMotion:
		var jm := ev as InputEventJoypadMotion
		if absf(jm.axis_value) < 0.6:
			return ""
		return "a:%d:%d" % [jm.axis, 1 if jm.axis_value > 0.0 else -1]
	return ""

static func is_pad(code: Variant) -> bool:
	return str(code).begins_with("j:") or str(code).begins_with("a:")

static func decode(code: String) -> InputEvent:
	var parts := code.split(":")
	if parts[0] == "a" and parts.size() == 3:
		var jm := InputEventJoypadMotion.new()
		jm.device = -1
		jm.axis = int(parts[1]) as JoyAxis
		jm.axis_value = float(parts[2])
		return jm
	if parts.size() != 2:
		return null
	if parts[0] == "j":
		var jb := InputEventJoypadButton.new()
		jb.device = -1
		jb.button_index = int(parts[1]) as JoyButton
		return jb
	if parts[0] == "k":
		var k := InputEventKey.new()
		k.physical_keycode = int(parts[1]) as Key
		return k
	if parts[0] == "m":
		var m := InputEventMouseButton.new()
		m.button_index = int(parts[1]) as MouseButton
		return m
	return null

static func code_name(code: String) -> String:
	var ev := decode(code)
	if ev is InputEventJoypadButton:
		var names: Dictionary = PS_BUTTONS if pad_family == "ps" else PAD_BUTTONS
		return str(names.get(int((ev as InputEventJoypadButton).button_index), "Pad %d" % (ev as InputEventJoypadButton).button_index))
	if ev is InputEventJoypadMotion:
		var jm := ev as InputEventJoypadMotion
		var up := jm.axis_value < 0.0
		match jm.axis:
			JOY_AXIS_LEFT_X: return "LS ←" if up else "LS →"
			JOY_AXIS_LEFT_Y: return "LS ↑" if up else "LS ↓"
			JOY_AXIS_RIGHT_X: return "RS ←" if up else "RS →"
			JOY_AXIS_RIGHT_Y: return "RS ↑" if up else "RS ↓"
			JOY_AXIS_TRIGGER_LEFT: return "L2" if pad_family == "ps" else "LT"
			JOY_AXIS_TRIGGER_RIGHT: return "R2" if pad_family == "ps" else "RT"
	if ev is InputEventMouseButton:
		match (ev as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return "LMB"
			MOUSE_BUTTON_RIGHT: return "RMB"
			MOUSE_BUTTON_MIDDLE: return "MMB"
			_: return "Mouse %d" % (ev as InputEventMouseButton).button_index
	if ev is InputEventKey:
		var kc := (ev as InputEventKey).physical_keycode
		return OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(kc)) if DisplayServer.get_name() != "headless" else OS.get_keycode_string(kc)
	return "?"

## Short label for the primary binding on the device in use, e.g. "E", "LMB" or "RT".
func key(action: String) -> String:
	var list: Array = (bindings.get(action, []) as Array).filter(func(c: Variant) -> bool: return is_pad(c) == pad_active)
	if list.is_empty():
		list = bindings.get(action, [])
	if list.is_empty():
		return "unbound"
	return code_name(str(list[0]))

## The fixed pause button for the device in use.
func pause_key() -> String:
	if not pad_active:
		return "Esc"
	return "Options" if pad_family == "ps" else "Start"

## The fixed "go back" button for the device in use.
func back_key() -> String:
	if not pad_active:
		return "Esc"
	return "Circle" if pad_family == "ps" else "B"

## Button art for a pad binding code ("" for keys and mouse).
static func glyph_of(code: String) -> String:
	var ev := decode(code)
	var id := ""
	if ev is InputEventJoypadButton:
		id = str(GLYPHS[pad_family].get(int((ev as InputEventJoypadButton).button_index), ""))
	elif ev is InputEventJoypadMotion:
		var jm := ev as InputEventJoypadMotion
		var neg := jm.axis_value < 0.0
		match jm.axis:
			JOY_AXIS_LEFT_X: id = "ls_left" if neg else "ls_right"
			JOY_AXIS_LEFT_Y: id = "ls_up" if neg else "ls_down"
			JOY_AXIS_RIGHT_X: id = "rs_left" if neg else "rs_right"
			JOY_AXIS_RIGHT_Y: id = "rs_up" if neg else "rs_down"
			JOY_AXIS_TRIGGER_LEFT: id = "l2" if pad_family == "ps" else "lt"
			JOY_AXIS_TRIGGER_RIGHT: id = "r2" if pad_family == "ps" else "rt"
	return "" if id == "" else "res://art/pad/%s/%s.svg" % [pad_family, id]

## Art for an action's pad binding, or "" if it has none.
func glyph(action: String) -> String:
	for c in bindings.get(action, []):
		if is_pad(c):
			return glyph_of(str(c))
	return ""

## Art for a button by the name shown in a prompt ("RT", "A", "LS"...), pad only.
func glyph_for_name(name: String) -> String:
	if name in ["LS", "RS"]:
		return "res://art/pad/%s/%s.svg" % [pad_family, name.to_lower()]
	if name == pause_key():
		return "res://art/pad/%s/%s.svg" % [pad_family, "options" if pad_family == "ps" else "start"]
	var pools := [bindings, FIXED]
	for pool: Dictionary in pools:
		for a in pool.keys():
			for c in pool[a]:
				if is_pad(c) and code_name(str(c)) == name:
					return glyph_of(str(c))
	var names: Dictionary = PS_BUTTONS if pad_family == "ps" else PAD_BUTTONS
	for b in names.keys():
		if names[b] == name:
			return glyph_of("j:%d" % b)
	return ""

static func family_of(device: int) -> String:
	var n := Input.get_joy_name(device).to_lower()
	for hint in ["ps3", "ps4", "ps5", "playstation", "dualsense", "dualshock", "sony", "wireless controller"]:
		if hint in n:
			return "ps"
	return "xbox"

## Track the device you last touched so every prompt names the right button.
func _input(event: InputEvent) -> void:
	var pad := pad_active
	if event.device == PadCursor.SYNTH:
		return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4):
		pad = true
		var fam := family_of(event.device)
		if fam != pad_family:
			pad_family = fam
			bindings_changed.emit()
	elif event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and (event as InputEventMouseMotion).relative.length() > 6.0 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		pad = false
	if pad != pad_active:
		pad_active = pad
		bindings_changed.emit()

## All bindings, e.g. "W / Up".
func keys(action: String) -> String:
	var list: Array = bindings.get(action, [])
	if list.is_empty():
		return "unbound"
	return " / ".join(list.map(func(c: Variant) -> String: return code_name(str(c))))

func set_option(name: String, value: Variant) -> void:
	set(name, value)
	apply()
	save()
