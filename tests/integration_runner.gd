extends Node
## Drives the real game (autoloads, world, avatar, HUD, menus) through the whole loop.
## Run: Godot --headless --path . -- --integration

var failures: Array[String] = []
var checks := 0

func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", msg)
	else:
		failures.append(msg)
		print("  FAIL ", msg)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func run(main: Node) -> int:
	print("SHUCK Simulator integration")
	var e := Game.empire
	var av: Avatar = main.avatar
	await frames(10)
	var stations := get_tree().get_nodes_in_group("stations")
	var kinds := {}
	for s in stations:
		kinds[s.kind] = int(kinds.get(s.kind, 0)) + 1
	check(int(kinds.get("bench", 0)) == 8 and int(kinds.get("sell", 0)) == 8, "a bench and sell pad in every zone")
	check(int(kinds.get("gate", 0)) == 7, "seven gates")
	check(kinds.has("shop") and kinds.has("crew") and kinds.has("pets") and kinds.has("reshell"), "HQ booths exist")
	check(get_tree().get_nodes_in_group("oysters").size() >= 30, "oyster beds are growing (%d)" % get_tree().get_nodes_in_group("oysters").size())
	check(main.refs.gates.size() == 7, "all gates closed on a fresh save")
	# --- a run opens on the dawn screen; the HUD hides until the day starts
	check(e.phase == "prep" and e.day == 1 and main.dawn != null and main.dawn.is_inside_tree(), "a new run opens on the dawn screen")
	check(not main.hud.visible and not av.input_enabled, "the HUD and the fisherman wait at dawn")
	main.open_menu("shop")
	check(main.menu == null, "booth menus stay shut while the dawn screen is up")
	check(Game.start_day() and e.phase == "work", "START DAY")
	await frames(3)
	check(main.dawn == null and main.hud.visible and av.input_enabled, "starting the day closes the dawn screen")
	var left0 := e.day_left
	await frames(10)
	check(e.day_left < left0, "the day clock runs")

	# --- walk
	var start := av.global_position
	Input.action_press("move_right")
	await frames(45)
	Input.action_release("move_right")
	check(av.global_position.distance_to(start) > 0.5, "WASD moves the fisherman")

	# --- rake
	var o := av.nearest_oyster(999.0)
	var guard := 0
	while e.bag_count() < 3 and guard < 200:
		guard += 1
		o = _oyster_in_zone(0, av)
		if o == null:
			await frames(5)
			continue
		av.global_position = o.global_position + Vector3(1.0, 0.2, 1.0)
		await frames(2)
		av.act(true)
		await frames(1)
	check(e.bag_count() >= 3, "raking oysters fills the bucket (%d)" % e.bag_count())
	check(int(e.stats.caught) >= 3, "caught stat counts")
	# --- shuck at the bench
	var bench := _station("bench", 0)
	av.global_position = bench.global_position + Vector3(0, 0.3, -1.2)
	await frames(4)
	check(av.station == bench, "standing at the bench registers")
	guard = 0
	while e.has_oysters() and guard < 400:
		guard += 1
		av.act()
	check(not e.has_oysters() and e.meat_count >= 3, "shucking turns oysters into meat (%d)" % e.meat_count)
	# --- sell
	var cash0 := e.cash
	var sell := _station("sell", 0)
	av.global_position = sell.global_position + Vector3(0, 0.3, 0)
	await frames(4)
	check(e.cash > cash0 and e.meat_count == 0, "stepping on the sell pad sells (%s)" % Num.cash(e.cash))
	# --- buy upgrades through the menu
	e.cash = 1e5
	check(not Game.buy_upgrade("rake") and e.level("rake") == 0, "no shopping while the day runs")
	check(not Game.unlock_zone(1), "no gates while the day runs")
	main.open_menu("shop")
	await frames(3)
	check(main.menu != null and not av.input_enabled, "menu opens and pauses input")
	check(main.menu.shut_lbl.visible and main.menu.spend_buttons.all(func(b: Button) -> bool: return b.disabled), "mid-day the menu is look-only")
	for tab in ["crew", "pets", "reshell", "map", "shop"]:
		main.open_menu(tab)
		await frames(2)
		check(main.menu.tab == tab and main.menu.list.get_child_count() > 0, "menu tab %s renders" % tab)
	main.close_menu()
	await frames(2)
	check(main.menu == null and av.input_enabled, "menu closes")
	e.phase = "prep"    # dawn for the shopping below (the real transitions are tested further down)
	check(Game.buy_upgrade("rake") and e.level("rake") == 1, "buy Rake Power at dawn")
	# --- gates
	check(Game.unlock_zone(1), "unlock Rocky Point")
	await frames(3)
	check(not main.refs.gates.has(1), "the gate opens")
	main.menu = null
	# --- crew
	e.cash = 1e7
	for id in ["deckhand", "deckhand", "shucker", "coordinator"]:
		Game.hire(id)
	await frames(3)
	check(main.crew_yard.npcs.get("deckhand", []).size() == 2, "hired deckhands appear")
	check(int(e.assignment()["deckhand"][1]) == 2 and main.crew_yard.shown_at("deckhand", 1) == 2, "unplaced crew work the best beach")
	# --- feed the Dock Bin yourself, train the crew
	var bin_st := _station("bin", 0)
	check(bin_st != null, "the Dock Bin is a station")
	e.bag = {"0": 4}
	e.bins[0] = 0.0
	e.bin_values[0] = 0.0
	av.global_position = bin_st.global_position + Vector3(0, 0.3, -1.8)
	await frames(4)
	check(av.station == bin_st, "standing at the Dock Bin registers")
	av.bin_t = 0.0
	av.use()
	check(e.bag_count() == 0 and float(e.bins[0]) >= 3.9, "use at the Dock Bin dumps the bucket there (%s)" % e.bins[0])
	var lv0 := e.train_level("shucker")
	check(Game.train("shucker") and e.train_level("shucker") == lv0 + 1, "train Shuckers")
	var sh: Node = main.crew_yard.npcs.get("shucker", [])[0]
	var sh_start: Vector3 = sh.position
	for i in 90:
		await get_tree().process_frame
	check(sh.mode != "wait" and sh.position.distance_to(sh_start) > 0.05, "a Shucker goes to work on the bin (%s)" % sh.mode)
	var sold0 := e.lifetime
	for i in 120:
		await get_tree().process_frame
	e.tick(60.0, false)
	check(e.lifetime > sold0, "crew earn on their own")
	# beach slots: fill Rocky Point, spill to the Shallows, then refuse
	while e.free_slots("deckhand") > 0:
		Game.hire("deckhand")
	check(not Game.hire("deckhand") and int(e.assignment()["deckhand"][1]) == Catalog.crew_slots(1, "deckhand"), "full beaches block hiring (Shallows, then Rocky Point)")
	var moved_before: int = main.crew_yard.shown_at("deckhand", 2)
	e.cash = 1e9
	check(Game.unlock_zone(2) and e.free_slots("deckhand") > 0, "a new gate opens crew slots")
	await frames(3)
	check(Game.hire("deckhand"), "hire into the new beach")
	await frames(3)
	check(int(e.assignment()["deckhand"][2]) == Catalog.crew_slots(2, "deckhand") and main.crew_yard.shown_at("deckhand", 2) > moved_before, "crew move up to the new best beach")
	check(Game.buy_lab() and Game.hire("rakebot"), "robots: lab + RakeBot")
	await frames(2)
	check(main.crew_yard.npcs.get("rakebot", []).size() == 1, "RakeBot shows up")
	# --- pets
	e.pearls = 100
	var pid := Game.hatch("common")
	await frames(3)
	check(pid != "" and av.pets.size() == 1, "hatched %s follows you" % pid)
	# --- events
	e.start_event("golden_tide")
	check(is_equal_approx(e.cash_mult(), Catalog.quality_mult(e.level("quality")) * e.shell_mult() * e.pet_mult() * 2.0), "Golden Tide doubles cash")
	e.event_id = ""
	# --- teleport
	av.teleport(WorldBuilder.zone_spawn(1))
	await frames(3)
	check(WorldBuilder.zone_at(av.global_position.x) == 1, "teleport to Rocky Point")
	e.phase = "work"
	# --- alt-tab: the world keeps running (idle game), the mouse is released, a held click is dropped
	av.holding = true
	var earned0 := e.lifetime
	# delivered down the whole tree, like the engine does on a real alt-tab
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	for i in 30:
		await get_tree().process_frame
	check(not get_tree().paused and main.pause_menu == null, "tabbing out does not pause the game")
	check(not av.holding and av.focus_lost, "tabbing out drops a held click and frees the mouse")
	check(e.lifetime > earned0, "the crew keep earning while the window is unfocused")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	await frames(2)
	check(not av.focus_lost, "clicking back in retakes control")
	# regression: pausing from inside that notification used to pause the world but fail to add the
	# menu, leaving the game frozen with no menu and no input
	var probe: Node = load("res://tests/focus_probe.gd").new()
	probe.main = main
	main.add_child(probe)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frames(3)
	check(main.pause_menu != null and main.pause_menu.is_inside_tree() and get_tree().paused, "a pause opened mid-notification still shows its menu")
	probe.queue_free()
	main.close_pause()
	await frames(2)
	check(not get_tree().paused and main.pause_menu == null, "and resumes cleanly")
	# --- pause menu
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	await frames(3)
	check(main.pause_menu != null and get_tree().paused, "Esc opens the pause menu and pauses the world")
	check(not main.avatar.input_enabled, "pause releases the mouse / stops input")
	var cash_paused := e.cash
	for p in ["howto", "controls", "settings", "main"]:
		main.pause_menu.show_page(p)
		await frames(2)
		check(main.pause_menu.body.get_child_count() > 0, "pause page %s renders" % p)
	for i in 30:
		await get_tree().process_frame
	check(e.cash == cash_paused, "nothing earns while paused")
	main.close_pause()
	await frames(2)
	check(main.pause_menu == null and not get_tree().paused and main.avatar.input_enabled, "resume unpauses")
	# --- rebinding
	var j := InputEventKey.new()
	j.physical_keycode = KEY_J
	Settings.rebind("jump", j)
	check(Settings.key("jump") == "J" and InputMap.action_has_event("jump", j), "jump rebound to J")
	var sp := InputEventKey.new()
	sp.physical_keycode = KEY_SPACE
	Settings.rebind("use", sp)
	check(Settings.key("use") == "Space" and Settings.keys("jump") == "J", "rebinding steals the key from its old action (%s / %s)" % [Settings.key("use"), Settings.keys("jump")])
	var m4 := InputEventMouseButton.new()
	m4.button_index = MOUSE_BUTTON_RIGHT
	Settings.rebind("interact", m4)
	check(Settings.key("interact") == "RMB", "mouse buttons can be bound")
	Settings.reset_bindings()
	check(Settings.key("jump") == "Space" and Settings.key("use") == "E" and Settings.key("interact") == "LMB", "reset restores defaults")
	# --- tutorial
	var tut: Tutorial = main.hud.tutorial
	tut.restart()
	await frames(2)
	check(tut.active and tut.step == 0, "tutorial starts at step 1")
	main.avatar.look_total += 1000.0
	await frames(3)
	check(tut.step == 1, "looking around advances the tutorial")
	check(tut.body_lbl.text.contains("W") and tut.body_lbl.text.contains("D"), "tutorial text names the bound keys")
	tut.skip()
	check(not tut.active and Settings.tutorial_done, "tutorial can be skipped")
	# --- the day cycle: placement at dawn, nightfall report, shenanigans, broken knees
	e.phase = "prep"
	var shal := int(e.assignment()["deckhand"][0])
	check(Game.alloc_move("deckhand", 0, 1) and int(e.assignment()["deckhand"][0]) == shal + 1, "place a deckhand on the Shallows at dawn")
	await frames(3)
	check(main.crew_yard.shown_at("deckhand", 0) == mini(shal + 1, CrewYard.MAX_SHOWN.deckhand), "the placement shows on the beach")
	main.open_prep()
	await frames(2)
	for tab in ["gear", "crew", "beaches", "pets"]:
		main.dawn.show_tab(tab)
		await frames(2)
		check(main.dawn.tab == tab and main.dawn.grid.get_child_count() > 0, "dawn tab %s shows cards" % tab)
	var lv_rake := e.level("rake")
	main.dawn.show_tab("gear")
	await frames(2)
	e.cash += e.upgrade_cost("rake")
	(main.dawn.grid.get_child(0).find_children("*", "Button", true, false)[0] as Button).pressed.emit()
	check(e.level("rake") == lv_rake + 1, "clicking a card's price tag buys it")
	main.dawn.start_day.emit()
	await frames(2)
	check(e.phase == "work" and main.dawn == null and main.avatar.input_enabled, "START DAY from the dawn screen")
	check(not Game.alloc_move("deckhand", 0, 1), "crew can't be moved mid-day")
	var day0 := e.day
	e.cash = e.debt_due() + 500.0
	Game.force_end_day()
	await frames(3)
	check(main.report != null and e.phase == "prep" and e.day == day0 + 1 and is_equal_approx(e.cash, 500.0), "nightfall: the shark takes his cut, the report shows")
	check(main.pause_menu == null and not main.avatar.input_enabled, "the report holds the game")
	main.report._finish_now()
	main.report._continue()
	await frames(3)
	check(main.report == null and main.dawn != null, "after the report: dawn")
	# --- call it a day early: refused while short, fast-forwards the crew once covered
	main.dawn.start_day.emit()
	await frames(2)
	e.cash = 0.0
	check(not Game.skip_day() and e.phase == "work", "can't call it a day while short")
	e.cash = e.debt_due() + 50.0
	var d1 := e.day
	var life1 := e.lifetime
	check(Game.skip_day() and e.day == d1 + 1 and main.report != null and float(main.report.report.get("skipped", 0.0)) > 100.0, "covered: hold to skip, the crew finish the clock (%ss)" % str(int(float(main.report.report.get("skipped", 0.0)))))
	check(e.lifetime > life1, "the crew earned through the skipped time")
	main.report._finish_now()
	main.report._continue()
	await frames(3)
	e.hazards = [{"id": "tide", "zone": 1, "crew": "", "paid": false}]
	check(Game.start_day(), "start a flooded day")
	await frames(20)
	var wet := 0
	for oy in get_tree().get_nodes_in_group("oysters"):
		if (oy as OysterPickup).zone_i == 1 and not (oy as OysterPickup).dead:
			wet += 1
	check(wet == 0 and e.role_rate("catch", 1) == 0.0, "a King Tide washes out Rocky Point's beds and its crew (%d left)" % wet)
	e.cash = 0.0
	Game.force_end_day()
	await frames(3)
	check(e.phase == "over" and main.report != null, "short on cash: he breaks your knees")
	main.report._finish_now()
	main.report._continue()
	await frames(8)
	check(e.phase == "prep" and e.day == 1 and e.zones_unlocked == 1 and e.crew.is_empty(), "a new run starts on day 1")
	check(main.refs.gates.size() == 7 and main.dawn != null, "the coast resets and dawn opens")
	check(is_instance_valid(main.avatar) and main.avatar.pets.size() == 1, "pets survive broken knees")
	# --- Old Gus's table: sit down, shoot dice, play War, see it on the table
	main.dawn.start_day.emit()
	await frames(2)
	var gt: GambleTable = main.refs.get("gamble", null)
	var gst := _station("gamble", 0)
	check(gt != null and gst != null, "Old Gus's table stands at HQ")
	e.day_hand = 1000.0
	e.cash = 1000.0
	main.avatar.global_position = gst.global_position + Vector3(0, 0.5, -1.6)
	await frames(4)
	check(main.avatar.station == gst, "standing at Gus's table registers")
	main.avatar.use()
	await frames(3)
	check(main.gamble != null and not main.avatar.input_enabled and not main.avatar.hands.layer.visible, "E sits you down at the table")
	var gu: GambleUI = main.gamble
	gu.set_share(1.0)
	var cash_g := e.cash
	await gu.play("shoot")
	check(gt.dice.size() == 2 and gt.dice.all(func(d: Node3D) -> bool: return d.visible), "the dice are thrown on the felt")
	var faces := [GambleTable.face_showing(gt.dice[0]), GambleTable.face_showing(gt.dice[1])]
	check(faces == gu.last.dice, "the dice land showing the roll %s (%s)" % [str(gu.last.dice), str(faces)])
	if gu.game.busy:
		check(e.cash == cash_g, "a point is set: nothing settles yet")
		gu.leave()
		await frames(2)
		check(is_equal_approx(e.cash, cash_g - 1000.0) and main.gamble == null, "leaving on a point forfeits the bet")
	else:
		check(absf(absf(e.cash - cash_g) - 1000.0) < 0.5, "the roll settled the bet even money (%s)" % Num.cash(e.cash - cash_g))
		gu.leave()
		await frames(2)
	check(main.gamble == null and main.avatar.input_enabled and main.avatar.hands.layer.visible, "leaving the table hands control back")
	e.day_hand = 1000.0
	e.cash = 5000.0
	main.open_gamble()
	await frames(2)
	gu = main.gamble
	gu.pick_game("war")
	await gu.play("deal")
	check(gt.cards.size() == 2 and absf(gt.cards[0].position.y - GambleTable.TOP_Y) < 0.1, "War: two cards dealt onto the felt")
	check(absf(gt.cards[0].rotation.z) < 0.01, "and turned face up")
	if gu.game.busy:
		await gu.play("war")
		check(gt.cards.size() == 7, "going to war burns three and deals two more")
	check(not gu.game.busy and e.day_gamble != 0.0, "the War round settled (%s today)" % Num.cash(e.day_gamble))
	gu.leave()
	await frames(2)
	# --- re-shell rebuilds the world
	e.phase = "prep"    # the Pearl Merchant only deals at dawn
	e._earn(e.reshell_cost())
	check(Game.reshell(), "Re-Shell")
	await get_tree().create_timer(1.6).timeout
	await frames(5)
	check(e.shells == 1 and e.zones_unlocked == 1, "run reset with a Golden Shell")
	check(main.refs.gates.size() == 7, "gates are back after the Re-Shell")
	check(is_instance_valid(main.avatar) and main.avatar.pets.size() == 1, "pets survive the Re-Shell")
	# --- title screen (built standalone; the real one sits behind a scene reload)
	var tm := TitleMenu.new()
	main.add_child(tm)
	await frames(2)
	var names := ["Continue", "Load", "New", "Settings", "Quit"]
	check(names.all(func(n: String) -> bool: return tm.holder.get_node_or_null(n) != null), "title menu: Continue, Load Save, New Game, Settings, Quit")
	tm.show_page("settings")
	await frames(2)
	check(tm.page == "settings" and tm.holder.get_child_count() > 0, "title settings page renders")
	tm.show_page("load")
	await frames(2)
	check(tm.page == "load", "title load page renders")
	tm.queue_free()
	print("")
	if failures.is_empty():
		print("PASS — %d checks" % checks)
		return 0
	print("FAIL — %d/%d" % [failures.size(), checks])
	for f in failures:
		print("   * ", f)
	return 1

func _station(kind: String, zone_i: int) -> Station:
	for s in get_tree().get_nodes_in_group("stations"):
		if s.kind == kind and s.zone_i == zone_i:
			return s
	return null

func _oyster_in_zone(z: int, av: Avatar) -> OysterPickup:
	var best: OysterPickup = null
	var bd := INF
	for o in get_tree().get_nodes_in_group("oysters"):
		var op := o as OysterPickup
		if op.zone_i != z or op.dead:
			continue
		var d := op.global_position.distance_to(av.global_position)
		if d < bd:
			bd = d
			best = op
	return best
