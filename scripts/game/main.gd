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
var _dawn_day := -1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	_build()
	Game.zone_unlocked.connect(_open_gate)
	Game.day_started.connect(_on_day_started)
	Game.day_ended.connect(show_report)
	Game.day_ending.connect(_forfeit_at_nightfall)
	Game.run_reset.connect(_on_run_reset)
	var args := OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()
	if "--pad" in args:
		Settings.pad_active = true
		Settings.bindings_changed.emit()
	if not Game.in_session:
		_enter_title()
		await _maybe_shot(args)
		return
	if "--integration" in args:
		await get_tree().process_frame
		open_prep()
		await get_tree().process_frame
		var runner: Node = load("res://tests/integration_runner.gd").new()
		add_child(runner)
		var code: int = await runner.run(self)
		get_tree().quit(code)
		return
	if "--boathouse" in args:
		Game.empire.runs = 3
		Game.empire.best_day = 14
		Game.empire.scrip = 128
		Game.empire.pearls = 17
		Game.empire.upgrades = {"rake": 3, "knife": 4, "bucket": 3, "quality": 2}
		Game.empire.training = {"deckhand": 1, "shucker": 1}
	elif "--demo" in args:
		_demo_state("--late" in args)
	# dev sessions skip dawn unless asked (--dawn); a real session opens on the dawn menu
	if "--dawn" in args or "--boathouse" in args or Game.save_enabled:
		_enter_phase()
		if "--walk" in args:
			await get_tree().process_frame
			walk_dock()
			for a in args:
				if a.begins_with("--stall="):
					for s in get_tree().get_nodes_in_group("stations"):
						if (s as Station).kind == a.split("=", true, 1)[1]:
							avatar.step_up(s as Station)
	else:
		Game.start_day()
	if "--report" in args and "--demo" in args and "--late" in args:
		# Exercise the full receipt, including optional rows, with late-game values.
		var e := Game.empire
		if e.phase == "prep":
			Game.start_day()
		e.day_hand = 1.34e9
		e.day_crew = 8.64e10
		e.day_gamble = -1.25e9
		e.day_stolen = 1.8e8
		e.hand_delivered = Catalog.ORDER_SIZE
		if "--knees" in args:
			e.cash = floorf(e.debt_due() * 0.8)
		if "--payoff" in args:
			e.loan_left = e.debt_due()
		show_report(e.end_day())
	elif "--report" in args:
		var lost := "--knees" in args
		var due := Catalog.debt(Game.empire.day)
		var bank := floorf(due * 0.8) if lost else 52000.0
		show_report({"day": Game.empire.day, "hand": 1840.0, "crew": 12650.0, "stolen": 900.0, "earned": 14490.0, "bank_before": bank,
			"due": due, "paid": not lost, "bank_after": maxf(0.0, bank - due), "loan_left": Game.empire.loan_left,
			"next_due": Catalog.debt(Game.empire.day + 1), "over": lost, "won": false,
			"scrip_gain": 5 if lost else 8, "scrip": 128, "run_scrip": 74, "scrip_detail": {"Sales": 3, "Kitchen": 2} if lost else {"Sales": 3, "Kitchen": 2, "Paid": 3}})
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
		if "--store" in args:
			get_window().size = Vector2i(1920, 1080)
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
		if "--nohud" in args and hud != null:
			hud.visible = false
		if "--notice" in args and Game.in_session:
			Game.banner.emit("ORDER FILLED", "The kitchen tipped you $739", UiKit.GOLD)
			await get_tree().create_timer(0.6, true).timeout
		if "--ledger" in args and Game.in_session:
			Input.action_press("ledger")
			await get_tree().create_timer(0.7, true).timeout
		var img := get_viewport().get_texture().get_image()
		print("Frame ", img.get_size())
		img.save_png(shot)
		print("SHUCK screenshot: ", shot)
		_quit()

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
	avatar.look_at_dir(-0.14, -0.19)
	avatar.menu_requested.connect(open_menu)
	avatar.counter_changed.connect(func(kind: String) -> void:
		hud.minimal(kind != ""))
	avatar.leave_table.connect(func() -> void:
		if gamble != null and is_instance_valid(gamble):
			gamble.leave())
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
	Counter.table = null
	if avatar != null and is_instance_valid(avatar):
		avatar.seated = false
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
		avatar.look_at_dir(0.53 + sin(title_t * 0.06) * 0.12, -0.10 + sin(title_t * 0.045) * 0.025)
	if avatar != null and is_instance_valid(avatar) and not get_tree().paused:
		WorldBuilder.blend_atmosphere(refs, avatar.global_position.x, dt, _night())
	_clock_ticks()
	if title == null and Game.empire.phase == "prep" and dawn == null and pause_menu == null and report == null and avatar.input_enabled and not avatar.seated and Input.is_action_just_pressed("ledger"):
		open_prep()
	if gamble != null and is_instance_valid(gamble):
		(refs.gamble as GambleTable).set_stake(gamble.bet, gamble.game.busy, _table_note())

## What the felt says about the hand in play (Gus only grunts).
func _table_note() -> String:
	var g := gamble.game
	if g is BlackjackGame:
		var bj := g as BlackjackGame
		if bj.busy and bj.player.size() > 0:
			return "You %d  ·  Gus %d" % [BlackjackGame.hand_value(bj.player), BlackjackGame.card_value(int(bj.dealer[0]))]
	elif g is CrapsGame and (g as CrapsGame).point > 0:
		return "Point %d" % (g as CrapsGame).point
	elif g is WarGame and (g as WarGame).tied:
		return "Tie! Go to war, or surrender?"
	if gamble.animating:
		return ""
	return gamble.msg_lbl.text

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
			var e := Game.empire
			show_report(e.final_report if not e.final_report.is_empty() else {"won": e.phase == "won", "over": e.phase == "over", "day": e.day, "bank_before": e.cash, "due": e.debt_due()})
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
	avatar.global_position = gt.stand_point() + Vector3(0, 0.5, 0)
	avatar.look_at_dir(PI, -0.42)
	avatar.velocity = Vector3.ZERO
	avatar.seated = true
	avatar.hands.layer.visible = false
	hud.minimal(true)
	# GambleUI keeps the rules and the bets; you play by picking things off the felt.
	gamble = GambleUI.new()
	gamble.table = gt
	gamble.visible = false
	ui.add_child(gamble)
	gamble.left.connect(close_gamble)
	Counter.table = gamble
	avatar.set_input(true)

func close_gamble() -> void:
	if gamble != null and is_instance_valid(gamble):
		if gamble.game != null and gamble.game.busy:
			gamble.leave()   # forfeits, then comes back here through `left`
			return
		gamble.queue_free()
	gamble = null
	Counter.table = null
	if avatar != null and is_instance_valid(avatar):
		avatar.seated = false
		avatar.hands.layer.visible = title == null
		if pause_menu == null and report == null and dawn == null and menu == null:
			avatar.set_input(true)
	if hud != null and is_instance_valid(hud):
		hud.minimal(false)

## Dawn: the clipboard takes focus until you walk the stalls or start work.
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
	avatar.hands.layer.visible = false
	dawn.start_day.connect(func() -> void: Game.start_day())
	dawn.walk.connect(walk_dock)
	if _dawn_day != Game.empire.day:
		_dawn_day = Game.empire.day
		# each morning starts in front of the stalls
		avatar.global_position = Vector3(22.0, 0.5, 14.6)
		avatar.velocity = Vector3.ZERO
		avatar.look_at_dir(PI, -0.08)
	if hud != null:
		hud.visible = false
	avatar.set_input(false)

## Leave the IOU on the clipboard and walk the stalls; the clock waits until you start the day.
func walk_dock() -> void:
	_close_dawn()
	avatar.hands.layer.visible = true
	if pause_menu == null and report == null:
		avatar.set_input(true)

func _close_dawn() -> void:
	if dawn_layer != null and is_instance_valid(dawn_layer):
		dawn_layer.queue_free()
	dawn_layer = null
	dawn = null
	if hud != null and is_instance_valid(hud):
		hud.visible = true

func _on_day_started() -> void:
	avatar.step_back()
	# Launch from the clipboard facing the flats, not the shop wall.
	if Game.empire.day == 1 and dawn != null:
		avatar.global_position = WorldBuilder.zone_spawn(0)
		avatar.velocity = Vector3.ZERO
		avatar.look_at_dir(-0.14, -0.19)
	close_menu(true)
	_close_dawn()
	avatar.hands.layer.visible = true
	if pause_menu == null and report == null:
		avatar.set_input(true)

## Nightfall: the outcome replaces the HUD. Continue → dawn (or a fresh run).
func show_report(rep: Dictionary) -> void:
	avatar.step_back()
	_close_dawn()
	hud.visible = false
	avatar.hands.layer.visible = false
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
	_dawn_day = -1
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
		if avatar.counter != "":
			avatar.step_back()
			get_viewport().set_input_as_handled()
			return
		if menu != null and is_instance_valid(menu):
			close_menu()
		else:
			open_pause()
		get_viewport().set_input_as_handled()

var closing := false

func _quit() -> void:
	if closing:
		return
	closing = true
	get_tree().paused = true
	Sfx.stop_all()
	# Let the audio mixer retire the looping voices before the streams are freed.
	await get_tree().create_timer(0.12, true).timeout
	get_tree().quit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit.call_deferred()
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
	if tab not in ["map", "gamble"]:
		return
	if pause_menu != null or report != null or dawn != null or gamble != null:
		return
	if tab == "gamble":
		open_gamble()
		return
	if menu != null and is_instance_valid(menu):
		menu.show_tab(tab)
		return
	menu = MenuUI.new()
	menu.tab = tab
	ui.add_child(menu)
	hud.hide()
	avatar.hands.layer.visible = false
	avatar.set_input(false)
	menu.closed.connect(func() -> void: close_menu())
	menu.start_day.connect(func() -> void: Game.start_day())
	menu.teleport.connect(func(zi: int) -> void: avatar.teleport(WorldBuilder.zone_spawn(zi)))

## force: the game closing it itself (kept for callers; the dawn screen is separate now).
func close_menu(force := false) -> void:
	if menu != null and is_instance_valid(menu):
		menu.queue_free()
		if not force:
			hud.show()
			avatar.hands.layer.visible = not avatar.seated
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
	# Don't stack the pause menu on top of another sheet or the work HUD.
	ui.visible = false
	if dawn_layer != null:
		dawn_layer.visible = false
	avatar.hands.layer.visible = false
	get_tree().paused = true
	avatar.set_input(false)
	pause_menu.resumed.connect(close_pause)
	pause_menu.quit_requested.connect(func() -> void:
		Game.write_save()
		Settings.save()
		_quit())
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
	ui.visible = title == null
	if dawn_layer != null:
		dawn_layer.visible = true
	avatar.hands.layer.visible = not avatar.seated and menu == null and dawn == null and report == null and title == null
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
	avatar.global_position = Vector3(12.0, 0.5, 1.9)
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
		_quit())
	if not OS.is_debug_build():
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--title-page="):
			title.show_page(a.split("=", true, 1)[1])

## --demo: a mid-game empire for screenshots.
func _demo_state(late := false) -> void:
	var e := Game.empire
	e.cash = 185000.0
	e.stats["sold"] = 6800
	e.stats["caught"] = 940
	e.stats["shucked"] = 910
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
	if late:
		# Stress the last gate, hiring tags and debt displays without touching a save.
		e.day = 43
		e.best_day = 42
		e.cash = 1.234e12
		e.haul_floor = 9.876e10
		e.loan_left = 8.765e11
		e.zones_unlocked = 7
		e.lab = true
		e.factory = 5
		e.crew = {"deckhand": 68, "shucker": 67, "coordinator": 6, "rakebot": 33, "shuckbot": 32, "selldrone": 34}
		e.meat_value = 1.234e10
		e.hazards.append({"id": "redtide", "zone": 5, "crew": "", "paid": false})
		e.hazards.append({"id": "wedding", "zone": -1, "crew": "", "paid": false})
	for i in range(1, e.zones_unlocked):
		_remove_gate(i, false)
	hud.tutorial.skip()
	Game.changed.emit()
