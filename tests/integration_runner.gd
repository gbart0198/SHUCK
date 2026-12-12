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

func _visible_button(parent: Node, prefix: String) -> Button:
	for b: Button in parent.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(prefix):
			return b
	return null

func _on_screen(control: Control) -> bool:
	if not control.is_visible_in_tree():
		return false
	var rect := control.get_global_rect()
	if not rect.has_area() or not control.get_viewport_rect().encloses(rect):
		return false
	var ancestor := control.get_parent()
	while ancestor is Control:
		if ancestor.clip_contents and not ancestor.get_global_rect().has_point(rect.get_center()):
			return false
		ancestor = ancestor.get_parent()
	return true

func _check_chimes() -> void:
	var clean := true
	for id in ["pop", "bucket", "perfect", "tier", "money", "paid", "pearl", "gus_hmph", "gus_hmm", "gus_laugh", "gus_bah", "gus_tsk", "gus_grumble"]:
		var wav := Sfx._cache[id] as AudioStreamWAV
		var pcm := wav.data
		var peak := 0
		for offset in range(0, pcm.size(), 2):
			peak = maxi(peak, absi(pcm.decode_s16(offset)))
		print("  ", id, " peak: ", peak, " / 32767")
		clean = clean and peak > 1000 and peak < 32767 and absi(pcm.decode_s16(pcm.size() - 2)) < 256
	check(clean, "reward chimes and Gus's grunts have signal, headroom and quiet tails")

func run(main: Node) -> int:
	print("SHUCK Simulator integration")
	var e := Game.empire
	var av: Avatar = main.avatar
	_check_chimes()
	var music := Sfx.music.stream as AudioStreamWAV
	var waves := Sfx.waves.stream as AudioStreamWAV
	check(music.loop_mode == AudioStreamWAV.LOOP_FORWARD and waves.loop_mode == AudioStreamWAV.LOOP_FORWARD and music.get_length() >= 63.9 and waves.get_length() >= 15.9, "music and waves imported as full forward loops")
	Settings.set_option("music", 0.0)
	Settings.set_option("effects", 0.0)
	Settings.set_option("surf", 0.0)
	Sfx._process(3.0)
	check(Sfx.music.volume_db <= -80 and Sfx.waves.volume_db <= -80, "independent soundtrack controls reach silence")
	Settings.set_option("music", 0.55)
	Settings.set_option("surf", 0.55)
	Settings.set_option("effects", 0.85)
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
	check(e.at_boathouse() and main.dawn != null and main.dawn.grid.get_child_count() == 3, "a new save opens at the Boathouse with three charters")
	check(not main.hud.visible and not av.input_enabled, "the HUD and the fisherman wait at dawn")
	main.open_pause()
	await frames(2)
	check(not main.dawn_layer.visible and not main.ui.visible, "pause hides the clipboard instead of stacking menus")
	main.close_pause()
	await frames(2)
	check(main.dawn_layer.visible and not main.hud.visible and not av.input_enabled, "resume restores the clipboard, not work controls")
	main.open_menu("shop")
	check(main.menu == null, "booth menus stay shut while the dawn screen is up")
	check(Game.choose_charter("union") and e.charter == "union", "sign a charter before launch")
	main.dawn.walk.emit()
	await frames(2)
	e.scrip = 300
	e.pearls = 100
	av.step_up(_station("crew", 0))
	await frames(2)
	var figurine: ShopItem
	for item in main.refs.shop_items:
		if item.id == "shucker":
			figurine = item
	check(figurine != null and "scrip" in figurine.info().tag and figurine.press() and e.train_level("shucker") == 1 and e.crew.is_empty(), "Boathouse figurines train future hires for scrip")
	av.step_back()
	check(Game.buy_lab() and Game.buy_factory(), "research permanent automation before launch")
	var pid := Game.hatch("common")
	await frames(3)
	check(pid != "" and av.pets.size() == 1, "hatched %s follows you" % pid)
	main.open_prep()
	await frames(2)
	check(Game.choose_charter("oyster"), "switch charters freely before launch")
	main.dawn.go_b.pressed.emit()
	check(e.phase == "work" and not Game.choose_charter("dry"), "launch locks the charter")
	await frames(3)
	check(main.dawn == null and main.hud.visible and av.input_enabled, "starting the day closes the dawn screen")
	check(not main.hud.ledger.visible and not main.hud.belt.visible, "no ledger or empty belt obstructs the opening view")
	Input.action_press("ledger")
	await frames(2)
	check(main.hud.ledger.visible and "Kitchen order" in main.hud.ledger_text(), "hold Tab to see the order in the ledger")
	Input.action_release("ledger")
	await frames(2)
	check(not main.hud.ledger.visible, "release Tab to put the ledger away")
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
	check(main.hud.rake_fill == 1.0 and main.hud.belt.visible, "a completed rake fills the reticle and reveals the belt")
	check(av.hands.bucket_count > 0 and av.hands.bucket.visible, "raked oysters show up in the bucket in your hand")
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
	await frames(2)
	var quote := e.meat_value * e.cash_mult() * 1.35
	check(main.hud.value_lbl.text == Num.cash(quote), "carried meat preview includes the Oyster bar charter")
	# --- sell
	var cash0 := e.cash
	var sell := _station("sell", 0)
	av.global_position = sell.global_position + Vector3(0, 0.3, 0)
	await frames(4)
	check(e.cash > cash0 and e.meat_count == 0, "stepping on the sell pad sells (%s)" % Num.cash(e.cash))
	check(is_equal_approx(e.cash - cash0, quote), "sell dock pays the quoted value")
	check(main.hud.last_sale == e.cash - cash0 and main.hud.sale_left > 0.0, "a hand delivery produces one receipt for the actual payout")
	var receipt: float = main.hud.last_sale
	e.crates[0] = 1.0
	e.crate_values[0] = 2.0
	check(Game.do_sell() > 0.0 and main.hud.last_sale == receipt, "crew-only sales leave the hand delivery receipt alone")
	# --- buy upgrades through the menu
	e.cash = 1e5
	check(not Game.buy_upgrade("rake") and e.level("rake") == 0, "no shopping while the day runs")
	check(not Game.unlock_zone(1), "no gates while the day runs")
	# --- the stalls: step up to a counter, look the goods over, step back
	var shop_st := _station("shop", 0)
	var rake_item: ShopItem = null
	for it_node in main.refs.shop_items:
		if (it_node as ShopItem).booth == "shop" and (it_node as ShopItem).id == "rake":
			rake_item = it_node
	check(rake_item != null and not rake_item.available(), "counter goods can't be picked from the boardwalk")
	av.step_up(shop_st)
	await frames(3)
	check(av.counter == "shop" and av.seated and rake_item.available() and main.hud.at_table, "use steps you up to Tackle & Tools")
	check(not rake_item.press(false) and not rake_item.info().can, "mid-day the goods are look-only")
	var pad_b := InputEventJoypadButton.new()
	pad_b.button_index = JOY_BUTTON_B
	pad_b.pressed = true
	av.capture_mouse(false)
	Input.parse_input_event(pad_b)
	await frames(3)
	check(av.counter == "" and not av.seated, "controller B steps back from the counter")
	main.open_menu("map")
	await frames(2)
	check(main.menu != null and main.menu.list.get_child_count() > 0, "the map opens")
	check(not main.hud.visible and not av.hands.layer.visible, "map replaces the work HUD and hands")
	var here_pill := false
	for l: Label in main.menu.find_children("Text", "Label", true, false):
		if l.text == "Here" and l.is_visible_in_tree():
			here_pill = true
	check(here_pill, "the map marks the beach you're standing on")
	var travel := _visible_button(main.menu, "GO")
	check(travel == null or not travel.disabled, "travel to other open beaches stays available while purchases are locked")
	if travel != null and not travel.disabled:
		travel.pressed.emit()
	else:
		main.close_menu()
	await frames(2)
	check(main.menu == null and av.input_enabled, "menu closes")
	check(main.hud.visible and av.hands.layer.visible, "leaving the map restores the work view")
	Game.force_end_day()
	await frames(2)
	main.report._finish_now()
	main.report._continue()
	await frames(2)
	main.dawn.walk.emit()
	await frames(2)
	check(e.day == 2 and not Game.buy_upgrade("rake") and e.level("rake") == 0, "day two: gear is locked even with scrip")
	# --- gates
	check(Game.unlock_zone(1), "unlock Rocky Point")
	await frames(3)
	check(not main.refs.gates.has(1), "the gate opens")
	main.menu = null
	# --- crew
	e.cash = 1e7
	av.step_up(_station("crew", 0))
	await frames(2)
	check(figurine.info().act == "Hire" and figurine.press() and e.owned("shucker") == 1 and not figurine.press(true), "same figurine now hires for cash with no training alternate")
	av.step_back()
	for id in ["deckhand", "deckhand", "coordinator"]:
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
	check(not Game.train("shucker") and e.train_level("shucker") == lv0, "training stays fixed during a run")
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
	check(not Game.buy_factory() and Game.hire("rakebot"), "robots: hire with permanent lab but no further research")
	await frames(2)
	check(main.crew_yard.npcs.get("rakebot", []).size() == 1, "RakeBot shows up")
	# --- pets
	check(Game.hatch("common") == "" and av.pets.size() == 1, "no hatching between days")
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
	check(not main.ui.visible and not av.hands.layer.visible, "pause hides the work view")
	var cash_paused := e.cash
	for p in ["howto", "controls", "settings", "main"]:
		main.pause_menu.show_page(p)
		await frames(2)
		check(main.pause_menu.body.get_child_count() > 0, "pause page %s renders" % p)
	var pm: PauseMenu = main.pause_menu
	var texts := func() -> String:
		var out: Array[String] = []
		for b in pm.body.find_children("*", "Button", true, false):
			out.append((b as Button).text)
		return " ".join(out)
	pm.device_view = "kb"
	pm.show_page("controls")
	await frames(2)
	var kb_text: String = texts.call()
	check(pm.body.find_children("*", "OptionButton", true, false).size() == 1 and "Space" in kb_text and not ("LS" in kb_text), "Controls page shows only keyboard bindings for keyboard & mouse")
	pm.device_view = "pad"
	pm.show_page("controls")
	await frames(2)
	var pad_text: String = texts.call()
	check("LS" in pad_text and not ("Space" in pad_text), "and only controller bindings for a controller")
	pm.device_view = ""
	for i in 30:
		await get_tree().process_frame
	check(e.cash == cash_paused, "nothing earns while paused")
	main.close_pause()
	await frames(2)
	check(main.pause_menu == null and not get_tree().paused and main.avatar.input_enabled, "resume unpauses")
	check(main.ui.visible and av.hands.layer.visible, "resume restores the work view")
	# --- rebinding
	var j := InputEventKey.new()
	j.physical_keycode = KEY_J
	Settings.rebind("jump", j)
	check(Settings.key("jump") == "J" and InputMap.action_has_event("jump", j), "jump rebound to J")
	var sp := InputEventKey.new()
	sp.physical_keycode = KEY_SPACE
	Settings.rebind("use", sp)
	check(Settings.key("use") == "Space" and Settings.keys("jump") == "J / A", "rebinding steals the key from its old action (%s / %s)" % [Settings.key("use"), Settings.keys("jump")])
	var m4 := InputEventMouseButton.new()
	m4.button_index = MOUSE_BUTTON_RIGHT
	Settings.rebind("interact", m4)
	check(Settings.key("interact") == "RMB", "mouse buttons can be bound")
	Settings.reset_bindings()
	check(Settings.key("jump") == "Space" and Settings.key("use") == "E" and Settings.key("interact") == "LMB", "reset restores defaults")
	# --- controller
	Settings.pad_active = true
	var family := Settings.pad_family
	Settings.pad_family = "xbox"
	check(Settings.key("interact") == "RT" and Settings.key("jump") == "A" and Settings.key("use") == "X" and Settings.key("end_day") == "Y" and Settings.pause_key() == "Start", "prompts name pad buttons once a pad is in use")
	var rt := InputEventJoypadMotion.new()
	rt.axis = JOY_AXIS_TRIGGER_RIGHT
	rt.axis_value = 1.0
	var ls := InputEventJoypadMotion.new()
	ls.axis = JOY_AXIS_LEFT_Y
	ls.axis_value = -1.0
	var view := InputEventJoypadButton.new()
	view.button_index = JOY_BUTTON_BACK
	view.pressed = true
	check(rt.is_action_pressed("interact") and ls.is_action_pressed("move_forward") and view.is_action_pressed("ledger"), "trigger rakes, left stick walks, View holds the ledger")
	var yaw0 := av.yaw
	Input.action_press("look_right", 1.0)
	await frames(5)
	Input.action_release("look_right")
	check(av.yaw < yaw0 - 0.01, "right stick turns the camera")
	var rb := InputEventJoypadButton.new()
	rb.button_index = JOY_BUTTON_RIGHT_SHOULDER
	rb.pressed = true
	Settings.rebind("jump", rb)
	check(Settings.key("jump") == "RB" and Settings.keys("jump").contains("Space"), "rebinding a pad button keeps the keyboard binding (%s)" % Settings.keys("jump"))
	Settings.reset_bindings()
	Settings.pad_family = "ps"
	check(Settings.key("interact") == "R2" and Settings.key("jump") == "Cross" and Settings.glyph("use").ends_with("ps/square.svg"), "PlayStation pads get PlayStation names and art")
	Settings.pad_family = family
	Settings.reset_bindings()
	Settings.pad_active = false
	check(Settings.key("jump") == "Space", "keyboard prompts come back with the keyboard")	# --- tutorial
	var tut: Tutorial = main.hud.tutorial
	tut.restart()
	await frames(2)
	check(tut.active and tut.step == 0, "tutorial starts at step 1")
	main.avatar.look_total += 1000.0
	await frames(3)
	check(tut.step == 1, "looking around advances the tutorial")
	check(tut.hint.contains("W") and tut.hint.contains("D"), "tutorial text names the bound keys")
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
	check(main.dawn.go_b.is_visible_in_tree() and not main.dawn.grid.is_visible_in_tree() and not main.dawn.pay_all.is_visible_in_tree(), "dawn initially prioritizes starting work, not allocation or payments")
	var details := main.dawn.find_child("DayDetails", true, false) as Button
	check(details != null and _on_screen(details) and _on_screen(main.dawn.go_b), "Start and Day details are on screen")
	if details != null:
		details.pressed.emit()
		await frames(4)
		check(_on_screen(main.dawn.bank_lbl), "one click reveals the bank in a usable details panel")
		var back := _visible_button(main.dawn, "Back")
		check(back != null and _on_screen(back), "day details have a visible return action")
		if back != null:
			back.pressed.emit()
			await frames(2)
			check(_on_screen(main.dawn.go_b) and not main.dawn.bank_lbl.is_visible_in_tree(), "Back returns to the short dawn summary")
	main.dawn.show_tab("beaches")
	await frames(2)
	check(main.dawn.grid.is_visible_in_tree() and main.dawn.grid.get_child_count() > 0, "the dawn clipboard shows crew placement on request")
	main.dawn.walk.emit()
	await frames(2)
	check(main.dawn == null and main.hud.visible and main.avatar.input_enabled and e.phase == "prep", "walk the stalls at dawn with the clock stopped")
	var lv_rake := e.level("rake")
	var stall_rake: ShopItem = null
	for it_node in main.refs.shop_items:
		if (it_node as ShopItem).booth == "shop" and (it_node as ShopItem).id == "rake":
			stall_rake = it_node
	main.avatar.step_up(_station("shop", 0))
	await frames(2)
	Input.action_press("ledger")
	await frames(2)
	check(main.dawn == null and main.avatar.counter == "shop", "item details don't open the clipboard over a counter")
	Input.action_release("ledger")
	check(not stall_rake.info().can and not stall_rake.press(false) and e.level("rake") == lv_rake, "run cash and scrip cannot upgrade tools between days")
	main.avatar.step_back()
	main.open_prep()
	await frames(2)
	check(main.dawn != null, "the IOU comes back up on request")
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
	check(not main.report.rows.is_visible_in_tree() and not main.report.btn.disabled, "nightfall continues without reading the breakdown")
	var after_payment := e.cash
	var after_scrip := e.scrip
	main.report.details_toggle.pressed.emit()
	await frames(2)
	main.report._finish_now()
	var row_count: int = main.report.rows.get_child_count()
	check(main.report.rows.is_visible_in_tree() and row_count > 0, "one click reveals the nightfall breakdown")
	main.report.details_toggle.pressed.emit()
	check(not main.report.rows.is_visible_in_tree(), "the breakdown collapses without advancing")
	main.report.details_toggle.pressed.emit()
	check(main.report.rows.get_child_count() == row_count and e.cash == after_payment and e.scrip == after_scrip, "reopening details neither duplicates rows nor settles twice")
	main.report._continue()
	await frames(3)
	check(main.report == null and main.dawn != null, "after the report: dawn")
	# --- call it a day early: refused while short, fast-forwards the crew once covered
	e.hazards.clear()  # a random strike could idle the only shucker for this timing check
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
	var banked := e.scrip
	check(main.report.report.scrip == banked and main.report.report.run_scrip > 0, "loss report includes permanent bank and this run's earnings")
	main.report._finish_now()
	main.report._continue()
	await frames(8)
	check(e.phase == "prep" and e.day == 1 and e.zones_unlocked == 1 and e.crew.is_empty(), "a new run starts on day 1")
	check(main.refs.gates.size() == 7 and main.dawn != null, "the coast resets and dawn opens")
	check(is_instance_valid(main.avatar) and main.avatar.pets.size() == 1, "pets survive broken knees")
	check(e.runs == 2 and e.scrip == banked and e.lab and e.factory == 1 and e.train_level("shucker") == 1, "wallet, training and robotics survive broken knees")
	main.dawn.walk.emit()
	await frames(2)
	main.avatar.step_up(_station("shop", 0))
	await frames(2)
	for it in main.refs.shop_items:
		if it.id == "rake":
			stall_rake = it
	check(stall_rake.press() and e.level("rake") == 1 and e.scrip == banked - 3, "spend the saved scrip at the tool counter")
	main.avatar.step_back()
	check(Game.reshell() and e.shells == 1 and e.runs == 2 and e.level("rake") == 1, "buy a permanent Golden Shell without a reset")
	main.open_prep()
	await frames(2)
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
	check(main.gamble != null and main.avatar.seated and main.avatar.input_enabled and not main.avatar.hands.layer.visible, "E sits you down at the table")
	var chips: ShopItem = null
	for t_node in main.refs.table_items:
		if (t_node as ShopItem).id == "bet_1.0":
			chips = t_node
	check(chips != null and chips.available() and chips.press(false) and is_equal_approx(main.gamble.share, 1.0), "stake it all by picking the black chips off the felt")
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
	check(main.gamble == null and main.avatar.input_enabled and not main.avatar.seated and main.avatar.hands.layer.visible, "leaving the table hands control back (input %s, seated %s, hands %s)" % [main.avatar.input_enabled, main.avatar.seated, main.avatar.hands.layer.visible])
	# A new haul replenishes the available stake after the dice game.
	e.day_hand += 1000.0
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
	check(not gu.game.busy and float(gu.last.delta) != 0.0, "the War round settled (%s today)" % Num.cash(e.day_gamble))
	# blackjack: pick the shoe off the felt, play a hand with the plaques
	var shoe: ShopItem = null
	var stand_plaque: ShopItem = null
	for t_node in main.refs.table_items:
		if (t_node as ShopItem).id == "blackjack":
			shoe = t_node
		elif (t_node as ShopItem).id == "act_1":
			stand_plaque = t_node
	e.day_hand += 1000.0
	check(shoe != null and shoe.press(false) and gu.game_id == "blackjack", "pick up Gus's card shoe to play blackjack")
	await get_tree().create_timer(0.1).timeout
	shoe.press(false)
	await get_tree().create_timer(2.2).timeout
	if gu.game.busy:
		check(stand_plaque.available() and str(stand_plaque.info().get("act", "")) == "Stand", "a live hand puts Stand on the felt")
		stand_plaque.press(false)
		await get_tree().create_timer(2.5).timeout
	check(not gu.game.busy and gu.last.has("bj") and gt.cards.size() >= 4, "the blackjack hand is dealt and settled on the table")
	gu.leave()
	await frames(2)
	e.cash = e.debt_due()
	Game.force_end_day()
	await frames(2)
	main.report._finish_now()
	main.report._continue()
	await frames(3)
	# Clearing the balance from dawn must land on a real, resumable ending.
	e.cash = e.loan_left
	await frames(2)
	main.dawn._refresh()
	main.dawn.pay_all.pressed.emit()
	await frames(3)
	check(e.phase == "won" and main.dawn == null and main.report != null and main.report.report.payoff, "dawn payoff opens victory instead of trapping the player in the shop")
	main.report.continued.emit()
	await frames(6)
	check(e.wins == 1 and e.at_boathouse() and main.dawn != null and e.level("rake") == 1 and e.shells == 1 and e.runs == 3, "a win returns to the Boathouse with records and purchases intact")
	main.dawn.start_day.emit()
	await frames(2)
	e.cash = e.debt_due() + 900.0
	Game.force_end_day()
	await frames(2)
	main.report._finish_now()
	main.report._continue()
	await frames(3)
	var retire := main.dawn.find_child("RetireRun", true, false) as Button
	check(retire != null and retire.is_visible_in_tree(), "retirement is available between days")
	if retire != null:
		banked = e.scrip
		retire.pressed.emit()
		await frames(2)
		var cancel := main.dawn.find_child("CancelRetire", true, false) as Button
		cancel.pressed.emit()
		check(e.runs == 3 and e.cash == 900.0, "cancel retirement without losing this run")
		await frames(2)
		(main.dawn.find_child("RetireRun", true, false) as Button).pressed.emit()
		await frames(2)
		(main.dawn.find_child("ConfirmRetire", true, false) as Button).pressed.emit()
		await frames(8)
		check(main.dawn != null and e.at_boathouse() and e.cash == 0 and e.scrip == banked and e.runs == 4 and e.wins == 1, "confirmed retirement returns to the Boathouse, no duplicate payout")
	# --- title screen (built standalone; the real one sits behind a scene reload)
	var tm := TitleMenu.new()
	main.add_child(tm)
	await frames(2)
	var names := ["Continue", "Load", "New", "Settings", "Quit"]
	check(names.all(func(n: String) -> bool: return tm.holder.get_node_or_null(n) != null), "title menu: Continue, Load Save, New Game, Settings, Quit")
	tm.show_page("settings")
	await frames(2)
	check(tm.page == "settings" and tm.holder.get_child_count() > 0, "title settings page renders")
	var audio := _visible_button(tm, "Show more audio")
	check(audio != null, "detailed audio settings are initially collapsed")
	if audio != null:
		audio.pressed.emit()
		await frames(2)
		check(_visible_button(tm, "Hide more audio") != null, "one click opens the audio mix")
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
