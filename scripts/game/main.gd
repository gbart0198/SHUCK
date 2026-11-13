extends Node
## Builds the coast, drops the fisherman in (first person), wires HUD, menus, pause and tutorial.
## One persistent world, no levels.

var world: Node3D
var refs: Dictionary
var avatar: Avatar
var crew_yard: CrewYard
var ui: CanvasLayer
var hud: Hud
var menu: MenuUI
var pause_layer: CanvasLayer
var pause_menu: PauseMenu
var title: TitleMenu
var title_t := 0.0
var _pause_pending := false
var report_layer: CanvasLayer
var report: DayReport
var dawn_layer: CanvasLayer
var dawn: DawnScreen
var gamble: GambleUI
var _tick_s := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	Game.zone_unlocked.connect(_open_gate)
	Game.reshelled.connect(func() -> void:
		# A Re-Shell rebuilds the world from scratch: gates come back, crew go home.
		await get_tree().create_timer(1.2).timeout
		await _rebuild()
		open_prep())
	Game.day_started.connect(_on_day_started)
	Game.day_ended.connect(show_report)
	Game.day_ending.connect(_forfeit_at_nightfall)
	Game.run_reset.connect(_on_run_reset)
	var args := OS.get_cmdline_user_args()
	if not Game.in_session:
		_enter_title()
		await _maybe_shot(args)
		return
	if Game.offline_earned > 0.0 and not "--integration" in args:
		hud.show_offline(Game.offline_earned, Game.offline_seconds)
	if "--integration" in args:
		await get_tree().process_frame
		open_prep()
		await get_tree().process_frame
		var runner: Node = load("res://tests/integration_runner.gd").new()
		add_child(runner)
		var code: int = await runner.run(self)
		get_tree().quit(code)
		return
	if "--demo" in args:
		_demo_state()
	# dev sessions skip dawn unless asked (--dawn); a real session opens on the dawn menu
	if "--dawn" in args or Game.save_enabled:
		_enter_phase()
	else:
		Game.start_day()
	if "--report" in args:
		show_report({"day": Game.empire.day, "hand": 1840.0, "crew": 12650.0, "stolen": 900.0, "earned": 14490.0, "bank_before": 52000.0,
			"due": Catalog.debt(Game.empire.day), "paid": true, "bank_after": 52000.0 - Catalog.debt(Game.empire.day), "loan_left": Game.empire.loan_left,
			"next_due": Catalog.debt(Game.empire.day + 1), "over": "--knees" in args, "won": false})
	for a in args:
		if a.begins_with("--gamble="):
			# dev: sit at Old Gus's table and play one round of dice or war
			var g := a.split("=", true, 1)[1]
			Game.empire.day_hand = maxf(Game.empire.day_hand, 4000.0)
			open_gamble()
			if gamble:
				gamble.pick_game(g)
				get_tree().create_timer(0.6).timeout.connect(func() -> void: gamble.play("shoot" if g == "dice" else "deal"))
	if "--at-bench" in args:
		avatar.global_position = Vector3(14, 0.5, 4.4)
		avatar.look_at_dir(PI, -0.36)
	for a in args:
		if a.begins_with("--look="):
			var p := a.split("=", true, 1)[1].split(",")
			avatar.global_position = Vector3(float(p[0]), 0.5, float(p[1]))
			avatar.look_at_dir(deg_to_rad(float(p[2])), deg_to_rad(float(p[3])) if p.size() > 3 else 0.0)
		if a.begins_with("--menu="):
			if dawn != null:
				dawn.show_tab(a.split("=", true, 1)[1])
			else:
				open_menu(a.split("=", true, 1)[1])
	if "--pause" in args:
		open_pause()
		await get_tree().process_frame
		for a in args:
			if a.begins_with("--pause-page="):
				pause_menu.show_page(a.split("=", true, 1)[1])
	await _maybe_shot(args)

## --shot=path: wait (--shot-delay), optionally land PERFECT stabs (--perfect), save a PNG, quit.
func _maybe_shot(args: PackedStringArray) -> void:
	var shot := ""
	for a in args:
		if a.begins_with("--shot="):
			shot = a.split("=", true, 1)[1]
	if shot != "":
		var delay := 3.0
		for a in args:
			if a.begins_with("--shot-delay="):
				delay = float(a.split("=", true, 1)[1])
		await get_tree().create_timer(delay, true).timeout
		if "--perfect" in args and Game.in_session:
			# dev: land a few PERFECT stabs right before the capture to show the feedback
			for k in 6:
				avatar.meter_t = 0.5 / 1.35
				avatar.act()
				await get_tree().create_timer(0.12, true).timeout
		var img := get_viewport().get_texture().get_image()
		img.save_png(shot)
		print("SHUCK screenshot: ", shot)
		get_tree().quit()

func _build() -> void:
	world = Node3D.new()
	world.name = "WorldRoot"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	refs = WorldBuilder.build(world)
	for i in refs.gates.keys():
		if Game.empire.can_enter(int(i)):
			_remove_gate(int(i), false)
	crew_yard = CrewYard.new()
	crew_yard.setup(refs)
	world.add_child(crew_yard)
	avatar = Avatar.new()
	avatar.world = world
	world.add_child(avatar)
	avatar.global_position = WorldBuilder.zone_spawn(0)
	avatar.menu_requested.connect(open_menu)
	ui = CanvasLayer.new()
	ui.layer = 10
	ui.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(ui)
	hud = Hud.new()
	hud.avatar = avatar
	ui.add_child(hud)

func _rebuild() -> void:
	close_menu(true)
	if gamble != null and is_instance_valid(gamble):
		gamble.queue_free()
	gamble = null
	_close_dawn()
	for n in [world, ui]:
		if n != null and is_instance_valid(n):
			n.queue_free()
	await get_tree().process_frame
	_build()

func _process(dt: float) -> void:
	if title != null:
		# title screen: drift the camera slowly along the coast
		title_t += dt
		avatar.look_at_dir(-0.75 + sin(title_t * 0.06) * 0.35, -0.07 + sin(title_t * 0.045) * 0.03)
	if avatar != null and is_instance_valid(avatar) and not get_tree().paused:
		WorldBuilder.blend_atmosphere(refs, avatar.global_position.x, dt, _night())
	_clock_ticks()

## How far into the night we are (0 = dawn light, 1 = full dark): the day starts in the game's usual
## dusky light and sinks into night over its last half.
func _night() -> float:
	var e := Game.empire
	if title != null or not Game.in_session:
		return 0.0
	match e.phase:
		"work": return smoothstep(0.45, 1.0, 1.0 - e.day_left / Catalog.DAY_SECONDS) * 0.8
		"over": return 0.85
	return 0.0

## The last ten seconds of the day tick out loud.
func _clock_ticks() -> void:
	var e := Game.empire
	if e.phase != "work" or get_tree().paused:
		_tick_s = -1
		return
	var s := int(ceil(e.day_left))
	if s != _tick_s and s <= 10 and s > 0:
		Sfx.play("tick" if s % 2 == 0 else "tock", -6.0 + (10.0 - float(s)) * 0.4)
	_tick_s = s

# ------------------------------------------------------------------ the day cycle
## Whatever the run's phase calls for when a session starts.
func _enter_phase() -> void:
	match Game.empire.phase:
		"prep":
			open_prep()
		"over", "won":
			# the shark came while you were away: the run is gone
			Game.new_run()
		_:
			pass

## Nightfall while a round is still open at the table: it's forfeited before the shark counts.
func _forfeit_at_nightfall() -> void:
	if gamble != null and gamble.game != null and gamble.game.busy:
		Game.empire.gamble_settle(gamble.game.forfeit())

## Sit down at Old Gus's table: stand at it, look at the felt, hands away, a strip of UI below.
func open_gamble() -> void:
	var gt: GambleTable = refs.get("gamble", null)
	if gt == null or Game.empire.phase != "work" or gamble != null:
		return
	avatar.set_input(false)
	avatar.global_position = gt.stand_point() + Vector3(0, 0.5, 0)
	avatar.look_at_dir(PI, -0.36)
	avatar.hands.layer.visible = false
	hud.minimal(true)
	gamble = GambleUI.new()
	gamble.table = gt
	ui.add_child(gamble)
	gamble.left.connect(close_gamble)

func close_gamble() -> void:
	if gamble != null and is_instance_valid(gamble):
		if gamble.game != null and gamble.game.busy:
			gamble.leave()   # forfeits, then comes back here through `left`
			return
		gamble.queue_free()
	gamble = null
	if avatar != null and is_instance_valid(avatar):
		avatar.hands.layer.visible = title == null
		if pause_menu == null and report == null and dawn == null and menu == null:
			avatar.set_input(true)
	if hud != null and is_instance_valid(hud):
		hud.minimal(false)

## Dawn: the shop screen (DawnScreen) covers everything, the HUD hides, until you START the day.
func open_prep() -> void:
	if Game.empire.phase != "prep" or title != null:
		return
	close_menu(true)
	if dawn != null and is_instance_valid(dawn):
		return
	dawn_layer = CanvasLayer.new()
	dawn_layer.layer = 20
	dawn_layer.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(dawn_layer)
	dawn = DawnScreen.new()
	dawn_layer.add_child(dawn)
	dawn.start_day.connect(func() -> void: Game.start_day())
	if hud != null:
		hud.visible = false
	avatar.set_input(false)

func _close_dawn() -> void:
	if dawn_layer != null and is_instance_valid(dawn_layer):
		dawn_layer.queue_free()
	dawn_layer = null
	dawn = null
	if hud != null and is_instance_valid(hud):
		hud.visible = true

func _on_day_started() -> void:
	close_menu(true)
	_close_dawn()
	if pause_menu == null and report == null:
		avatar.set_input(true)

## Nightfall: the tally screen over everything. Continue → dawn (or a fresh run).
func show_report(rep: Dictionary) -> void:
	close_menu(true)
	if gamble != null:
		gamble.game = null
		close_gamble()
	if report_layer != null and is_instance_valid(report_layer):
		report_layer.queue_free()
	report_layer = CanvasLayer.new()
	report_layer.layer = 35
	report_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(report_layer)
	report = DayReport.new()
	report.report = rep
	report_layer.add_child(report)
	avatar.set_input(false)
	report.continued.connect(func() -> void:
		report_layer.queue_free()
		report_layer = null
		report = null
		if Game.empire.phase in ["over", "won"]:
			Game.new_run()
		else:
			open_prep())

func _on_run_reset() -> void:
	await _rebuild()
	open_prep()

func _unhandled_input(event: InputEvent) -> void:
	if title != null:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		if pause_menu != null:
			return
		if report != null:
			return
		if gamble != null:
			gamble.leave()
			get_viewport().set_input_as_handled()
			return
		if menu != null and is_instance_valid(menu):
			close_menu()
		else:
			open_pause()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	# Alt-tabbing away does NOT pause: it's an idle game, the crew keep earning while you're gone.
	# We just let go of the mouse and drop any held click; clicking back in retakes control.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and avatar != null and is_instance_valid(avatar):
		avatar.release_focus_state()

func _open_gate(i: int) -> void:
	_remove_gate(i, true)

func _remove_gate(i: int, animate: bool) -> void:
	var g: Node3D = refs.gates.get(i, null)
	if g == null or not is_instance_valid(g):
		return
	refs.gates.erase(i)
	for c in g.get_children():
		if c is StaticBody3D:
			c.queue_free()
	if not animate:
		g.queue_free()
		return
	Fx.burst(world, g.global_position + Vector3(0, 2, -2), Catalog.zone(i).accent, 20, 4.0, 0.15)
	var tw := g.create_tween()
	tw.tween_property(g, "position:y", -6.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(g.queue_free)

func open_menu(tab: String) -> void:
	if pause_menu != null or report != null or dawn != null or gamble != null:
		return
	if tab == "gamble":
		open_gamble()
		return
	hud.tutorial.notify("menu_" + tab)
	if menu != null and is_instance_valid(menu):
		menu.show_tab(tab)
		return
	menu = MenuUI.new()
	menu.tab = tab
	ui.add_child(menu)
	avatar.set_input(false)
	menu.closed.connect(func() -> void: close_menu())
	menu.start_day.connect(func() -> void: Game.start_day())
	menu.teleport.connect(func(zi: int) -> void: avatar.teleport(WorldBuilder.zone_spawn(zi)))

## force: the game closing it itself (kept for callers; the dawn screen is separate now).
func close_menu(force := false) -> void:
	if menu != null and is_instance_valid(menu):
		menu.queue_free()
	menu = null
	if avatar != null and is_instance_valid(avatar) and pause_menu == null and report == null and dawn == null and gamble == null:
		avatar.set_input(true)
	Game.write_save()

## Opens the pause menu on the next idle frame. Building it immediately could happen mid-notification
## (e.g. a window focus change), where add_child() fails: the old code had already paused the world,
## leaving the game frozen with no menu and no input. The world is only paused once the menu exists.
func open_pause() -> void:
	if _pause_pending or (pause_menu != null and is_instance_valid(pause_menu)):
		return
	_pause_pending = true
	_open_pause_now.call_deferred()

func _open_pause_now() -> void:
	_pause_pending = false
	if not is_inside_tree() or (pause_menu != null and is_instance_valid(pause_menu)):
		return
	pause_layer = CanvasLayer.new()
	pause_layer.layer = 40
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)
	pause_menu = PauseMenu.new()
	pause_layer.add_child(pause_menu)
	if hud != null:
		hud.tutorial.notify("pause")
		hud._process(0.0)
	get_tree().paused = true
	avatar.set_input(false)
	pause_menu.resumed.connect(close_pause)
	pause_menu.quit_requested.connect(func() -> void:
		Game.write_save()
		Settings.save()
		get_tree().quit())
	pause_menu.main_menu_requested.connect(func() -> void:
		menu = null
		Game.end_session()
		Settings.save()
		get_tree().paused = false
		get_tree().call_deferred("reload_current_scene"))
	pause_menu.tutorial_replay.connect(func() -> void: hud.tutorial.restart())
	pause_menu.tutorial_skip.connect(func() -> void: hud.tutorial.skip())
	Sfx.play("click", -10.0)

func close_pause() -> void:
	if pause_layer != null and is_instance_valid(pause_layer):
		pause_layer.queue_free()
	pause_layer = null
	pause_menu = null
	get_tree().paused = false
	if menu == null and report == null and dawn == null and gamble == null:
		avatar.set_input(true)
	Game.write_save()

## Title screen: the world as a backdrop (no HUD, no hands, no input) under the main menu.
func _enter_title() -> void:
	ui.visible = false
	avatar.set_input(false)
	avatar.capture_mouse(false)
	avatar.hands.layer.visible = false
	avatar.global_position = Vector3(7.0, 0.5, 9.5)
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	title = TitleMenu.new()
	layer.add_child(title)
	title.started.connect(func() -> void:
		Sfx.play("fanfare", -8.0)
		get_tree().call_deferred("reload_current_scene"))
	title.quit_requested.connect(func() -> void:
		Settings.save()
		get_tree().quit())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--title-page="):
			title.show_page(a.split("=", true, 1)[1])

## --demo: a mid-game empire for screenshots.
func _demo_state() -> void:
	var e := Game.empire
	e.cash = 185000.0
	e.day = 9
	e.loan_left = Catalog.LOAN_TOTAL - 260000.0
	e.hazards = [{"id": "tide", "zone": 1, "crew": "", "paid": false}, {"id": "strike", "zone": -1, "crew": "shucker", "paid": false}]
	e.total_earned = 900000.0
	e.lifetime = 900000.0
	e.pearls = 64
	e.upgrades = {"rake": 9, "bucket": 8, "knife": 9, "quality": 4, "speed": 3, "luck": 2, "magnet": 1, "warehouse": 6}
	e.crew = {"deckhand": 12, "shucker": 9, "coordinator": 3}
	e.zones_unlocked = 4
	e.pets = ["otter", "puffer", "hermit"]
	e.equipped = [0, 1, 2]
	e.bag = {"0": 5, "3": 4}
	e.meat_count = 6
	e.meat_value = 300.0
	for i in [1, 2, 3]:
		_remove_gate(i, false)
	hud.tutorial.skip()
	Game.changed.emit()
