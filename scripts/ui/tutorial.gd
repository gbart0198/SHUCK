extends Control
class_name Tutorial
## One short hint in the normal prompt slot. Never requires a detour into a shop or a jump.

var avatar: Avatar
var active := false
var step := 0
const TOTAL := 6
var hint := ""
var base := 0.0
var start_walk := 0.0
var elapsed := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Settings.bindings_changed.connect(_show)
	if not Settings.tutorial_done:
		_enter(mini(4, Settings.tutorial_step))

func restart() -> void:
	Settings.tutorial_done = false
	_enter(0)

func skip() -> void:
	active = false
	Settings.tutorial_done = true
	Settings.save()

func _enter(index: int) -> void:
	step = index
	active = true
	elapsed = 0.0
	base = avatar.look_total
	start_walk = avatar.walked
	Settings.tutorial_step = step
	Settings.save()
	_show()

func _show() -> void:
	match step:
		0: hint = "Look around with the right stick" if Settings.pad_active else "Move your mouse to look around"
		1: hint = "[LS] Wade out to the oyster beds" if Settings.pad_active else "[%s%s%s%s] Wade out to the oyster beds" % [Settings.key("move_forward"), Settings.key("move_left"), Settings.key("move_back"), Settings.key("move_right")]
		2: hint = "[%s] Hold to rake the nearest oyster" % Settings.key("interact")
		3: hint = "Take your oysters to the shuck bench"
		4: hint = "Step onto the sell dock"
		5: hint = "[%s] Hold to check your ledger: run, scrip, charter, debt" % Settings.key("ledger")

func _process(dt: float) -> void:
	if not active or not avatar.input_enabled or Game.empire.phase != "work" or not is_visible_in_tree():
		return
	elapsed += dt
	var e := Game.empire
	match step:
		0:
			if avatar.look_total - base > 140.0 or avatar.walked - start_walk > 2.0 or elapsed > 5.0:
				_enter(1)
		1:
			if avatar.walked - start_walk > 2.0 or avatar.position.z < -1.0 or elapsed > 5.0:
				_enter(2)
		2:
			if e.bag_full() or e.meat_count > 0:
				_enter(3)
		3:
			if e.meat_count > 0 and not e.has_oysters():
				_enter(4)
			elif not e.has_oysters():
				_enter(2)
		4:
			if e.meat_count == 0:
				_enter(5)
		5:
			if elapsed > 7.0 or Input.is_action_pressed("ledger"):
				skip()
