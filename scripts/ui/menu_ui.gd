extends Control
class_name MenuUI
## The map is the only live page. All permanent goods belong at physical counters.
## Rows keep a refresh callable so prices/affordability update live without rebuilding.

signal closed
signal teleport(zone_i: int)
signal start_day

var tab := "map"
var list: VBoxContainer
var header: Label
var sub: Label
var cash_chip: PanelContainer
var refreshers: Array[Callable] = []
var refresh_t := 0.0
var pet_count := -1
## Buttons that spend money: only live at dawn (Empire.shop_open). Locked while the day runs.
var spend_buttons: Array[Button] = []
var start_b: Button
var close_b: Button

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.04, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(dim)
	var win := UiKit.panel(UiKit.PANEL)
	win.custom_minimum_size = Vector2(1120, 780)
	UiKit.anchor(win, Control.PRESET_CENTER, Vector2(-560, -390))
	add_child(win)
	var v := UiKit.vbox(8)
	win.add_child(v)
	var top := UiKit.hbox(8)
	v.add_child(top)
	top.add_child(UiKit.spacer())
	# at dawn the window only closes by starting the day
	start_b = UiKit.button("Start day", func() -> void: start_day.emit(), UiKit.S, UiKit.GREEN)
	start_b.custom_minimum_size = Vector2(170, 50)
	top.add_child(start_b)
	close_b = UiKit.button("Close", close, UiKit.S, UiKit.RED)
	close_b.custom_minimum_size = Vector2(54, 50)
	top.add_child(close_b)
	var head := UiKit.hbox(12)
	v.add_child(head)
	var hv := UiKit.vbox(0)
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(hv)
	header = UiKit.title("", UiKit.L, UiKit.CREAM)
	hv.add_child(header)
	sub = UiKit.label("", UiKit.S, UiKit.SAND)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hv.add_child(sub)
	var chips := UiKit.vbox(6)
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(chips)
	cash_chip = UiKit.chip("", UiKit.GOLD, UiKit.M)
	cash_chip.size_flags_horizontal = Control.SIZE_SHRINK_END
	chips.add_child(cash_chip)
	v.add_child(UiKit.rule())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	list = UiKit.vbox(8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	Game.changed.connect(_on_changed)
	show_tab(tab)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("use") and Game.empire.phase != "prep":
		close()
		get_viewport().set_input_as_handled()
		return
	for t in ["shop", "crew", "pets", "reshell", "map"]:
		if Game.empire.phase == "prep":
			break
		if InputMap.has_action("menu_" + t) and event.is_action_pressed("menu_" + t):
			if tab == t:
				close()
			else:
				show_tab(t)
			get_viewport().set_input_as_handled()
			return

func close() -> void:
	closed.emit()

func _on_changed() -> void:
	if tab == "pets" and Game.empire.pets.size() != pet_count:
		show_tab(tab)
		return
	_refresh()

func _process(dt: float) -> void:
	refresh_t -= dt
	if refresh_t <= 0.0:
		refresh_t = 0.25
		_refresh()

func _refresh() -> void:
	if cash_chip:
		UiKit.set_chip(cash_chip, Num.cash(Game.empire.cash))
	for r in refreshers:
		r.call()
	var open := Game.empire.shop_open()
	start_b.visible = Game.empire.phase == "prep"
	close_b.visible = not start_b.visible
	if start_b.visible:
		start_b.text = "Start run %d" % Game.empire.runs if Game.empire.at_boathouse() else "Start day %d" % Game.empire.day
	if not open:
		for b in spend_buttons:
			if is_instance_valid(b):
				b.disabled = true

func show_tab(id: String) -> void:
	if id != "map":
		return
	tab = id
	sub.text = ""
	refreshers.clear()
	spend_buttons.clear()
	for c in list.get_children():
		c.queue_free()
	match id:
		"shark": _shark()
		"beaches": _beaches()
		"shop": _shop()
		"crew": _crew()
		"pets": _pets()
		"reshell": _reshell()
		"map": _map()
	_refresh()

# ------------------------------------------------------------------ row helper
func _row(title: String, color: Color) -> Dictionary:
	var p := PanelContainer.new()
	var ps := UiKit.style(Color.TRANSPARENT, Color(UiKit.CREAM, 0.18), 0, 0)
	ps.border_width_bottom = 1
	ps.content_margin_left = 4
	p.add_theme_stylebox_override("panel", ps)
	list.add_child(p)
	var h := UiKit.hbox(14)
	p.add_child(h)
	var v := UiKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var t := UiKit.title(title, UiKit.M, UiKit.CREAM)
	v.add_child(t)
	var d := UiKit.label("", UiKit.S, UiKit.MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(d)
	return {"panel": p, "h": h, "v": v, "title": t, "desc": d}

func _buy_button(row: Dictionary, cb: Callable) -> Button:
	var b := _travel_button(row, cb)
	spend_buttons.append(b)
	return b

## Travel buttons are not spending: _refresh never blanket-disables them.
## Each row's refresher owns its disabled state (gates stay dawn-only).
func _travel_button(row: Dictionary, cb: Callable) -> Button:
	var b := UiKit.button("", cb, UiKit.S, UiKit.GREEN)
	b.add_theme_color_override("font_color", UiKit.GOLD)
	b.add_theme_color_override("font_hover_color", UiKit.GOLD)
	b.custom_minimum_size = Vector2(220, 60)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(row.h as HBoxContainer).add_child(b)
	return b

func _section(text: String) -> void:
	var l := UiKit.tag(text, UiKit.SAND)
	list.add_child(UiKit.spacer(0, 4))
	list.add_child(l)

# ------------------------------------------------------------------ tabs
func _shop() -> void:
	header.text = "Tackle & tools"
	sub.text = "Upgrade your tools or expand storage at every beach."
	for u in Catalog.UPGRADES:
		var id := str(u.id)
		var row := _row(str(u.name), UiKit.BLUE)
		var b := _buy_button(row, func() -> void: Game.buy_upgrade(id))
		refreshers.append(func() -> void:
			var e := Game.empire
			row.title.text = "%s  Lv %d" % [u.name, e.level(id)]
			row.desc.text = "%s  ·  %s" % [u.desc, _upgrade_effect(id)]
			if e.upgrade_maxed(id):
				b.text = "Maxed"
				b.disabled = true
			else:
				var c := e.upgrade_cost(id)
				b.text = Num.cash(c)
				b.disabled = e.cash < c)

func _upgrade_effect(id: String) -> String:
	var e := Game.empire
	var lv := e.level(id)
	match id:
		"rake": return "hit %s → %s" % [Num.short(Catalog.rake_damage(lv)), Num.short(Catalog.rake_damage(lv + 1))]
		"bucket": return "holds %d → %d" % [Catalog.bucket_capacity(lv), Catalog.bucket_capacity(lv + 1)]
		"knife": return "stab %s → %s" % [Num.short(Catalog.knife_damage(lv)), Num.short(Catalog.knife_damage(lv + 1))]
		"quality": return "price x%s → x%s" % [Num.short(Catalog.quality_mult(lv)), Num.short(Catalog.quality_mult(lv + 1))]
		"speed": return "speed %s → %s" % [Num.short(Catalog.walk_speed(lv)), Num.short(Catalog.walk_speed(lv + 1))]
		"luck": return "pearl %d%% → %d%%" % [int(Catalog.pearl_chance(lv) * 100.0), int(Catalog.pearl_chance(lv + 1) * 100.0)]
		"magnet": return "radius %s → %s" % [Num.short(Catalog.magnet_radius(lv)), Num.short(Catalog.magnet_radius(lv + 1))]
		"warehouse": return "storage %s → %s" % [Num.short(Catalog.storage_capacity(lv)), Num.short(Catalog.storage_capacity(lv + 1))]
	return ""

func _crew() -> void:
	header.text = "Hiring hall"
	sub.text = "Hire for extra hands or train your whole team. Place workers on the Beaches tab at dawn."
	_section("THE CREW")
	for c in Catalog.CREW:
		if bool(c.robot):
			continue
		_crew_row(c)
	_section("THE ROBOTICS LAB")
	var lab_row := _row("Robotics Lab", Color(0.3, 0.8, 0.8))
	var lab_b := _buy_button(lab_row, func() -> void: Game.buy_lab())
	refreshers.append(func() -> void:
		var e := Game.empire
		lab_row.desc.text = "Unlocks RakeBots, ShuckBots and Sell Drones"
		lab_b.text = "Built" if e.lab else Num.cash(Catalog.ROBOTICS_LAB_COST)
		lab_b.disabled = e.lab or e.cash < Catalog.ROBOTICS_LAB_COST)
	for c in Catalog.CREW:
		if bool(c.robot):
			_crew_row(c)
	var fac_row := _row("Mega-Factory", Color(0.3, 0.8, 0.8))
	var fac_b := _buy_button(fac_row, func() -> void: Game.buy_factory())
	refreshers.append(func() -> void:
		var e := Game.empire
		fac_row.title.text = "Mega-Factory  Lv %d" % e.factory
		fac_row.desc.text = "Doubles every robot's output (now x%s)" % Num.short(e.robot_mult())
		fac_b.text = "Needs lab" if not e.lab else Num.cash(e.factory_cost())
		fac_b.disabled = not e.lab or e.cash < e.factory_cost())

const ROLE_VERB := {"catch": "oysters/s", "shuck": "shucked/s", "sell": "sold/s"}

## One crew type: HIRE (more of them) and TRAIN / FIRMWARE (each one works faster).
func _crew_row(c: Dictionary) -> void:
	var id := str(c.id)
	var robot := bool(c.robot)
	var row := _row(str(c.name), Color(0.3, 0.8, 0.8) if robot else UiKit.ORANGE)
	var speed := UiKit.bar(UiKit.GREEN if not robot else Color(0.3, 0.8, 0.8), 6)
	speed.custom_minimum_size = Vector2(0, 6)
	(row.v as VBoxContainer).add_child(speed)
	var col := UiKit.vbox(6)
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(row.h as HBoxContainer).add_child(col)
	var hire_b := UiKit.button("", func() -> void: Game.hire(id), UiKit.S, UiKit.GREEN)
	hire_b.custom_minimum_size = Vector2(250, 44)
	spend_buttons.append(hire_b)
	col.add_child(hire_b)
	var train_b := UiKit.button("", func() -> void: Game.train(id), UiKit.S, UiKit.ORANGE)
	train_b.custom_minimum_size = Vector2(250, 44)
	spend_buttons.append(train_b)
	col.add_child(train_b)
	var word := "Firmware" if robot else "Training"
	refreshers.append(func() -> void:
		var e := Game.empire
		var lv := e.train_level(id)
		row.title.text = "%s  x%d  of %d slots" % [c.name, e.owned(id), e.total_slots(id)]
		var unit := e.unit_rate(id) * e.crew_mult()
		row.desc.text = "%s\n%s %s each  ·  %s Lv %d (x%s speed)  ·  team %s\n%s" % [c.desc, Num.short(unit), ROLE_VERB.get(str(c.role), "/s"), word, lv, Num.short(e.train_mult(id)), Num.rate(unit * float(e.owned(id))), _where(e, id)]
		speed.set_value(float(lv) / float(Catalog.TRAIN_MAX))
		if robot and not e.lab:
			hire_b.text = "Needs lab"
			hire_b.disabled = true
		elif e.free_slots(id) <= 0:
			hire_b.text = "Beaches full"
			hire_b.disabled = true
		else:
			var cost := e.hire_cost(id)
			hire_b.text = "Hire   %s" % Num.cash(cost)
			hire_b.disabled = e.cash < cost
		if e.train_maxed(id):
			train_b.text = "%s MAXED" % word.to_upper()
			train_b.disabled = true
		elif e.owned(id) <= 0:
			train_b.text = "%s  (hire one first)" % ("Upgrade" if robot else "Train")
			train_b.disabled = true
		else:
			var tc := e.train_cost(id)
			train_b.text = "%s +25%%  %s" % ["Upgrade" if robot else "Train", Num.cash(tc)]
			train_b.disabled = e.cash < tc)

func _pets() -> void:
	var e := Game.empire
	pet_count = e.pets.size()
	header.text = "Clam hatchery"
	sub.text = "Spend pearls (found while shucking) to crack Mystery Clams. Pets multiply ALL cash. Up to %d follow you; fuse 3 of the same pet into the next rarity." % Catalog.PET_SLOTS
	var pl := UiKit.title("", UiKit.M, UiKit.CREAM)
	list.add_child(pl)
	refreshers.append(func() -> void:
		pl.text = "Pearls: %s     Pet bonus: x%s" % [Num.short(float(Game.empire.pearls)), Num.short(Game.empire.pet_mult())])
	var clams := UiKit.hbox(10)
	list.add_child(clams)
	for c in Catalog.CLAMS:
		var cid := str(c.id)
		var b := UiKit.button("", func() -> void: Game.hatch(cid), UiKit.S, UiKit.PINK if cid == "common" else (UiKit.PURPLE if cid == "rare" else Color(0.9, 0.2, 0.35)))
		b.custom_minimum_size = Vector2(300, 80)
		spend_buttons.append(b)
		clams.add_child(b)
		refreshers.append(func() -> void:
			b.text = "%s\n%d pearls" % [c.name, int(c.cost)]
			b.disabled = Game.empire.pearls < int(c.cost))
	var tools := UiKit.hbox(10)
	list.add_child(tools)
	tools.add_child(UiKit.button("Equip best", func() -> void: Game.equip_best(), UiKit.S, UiKit.GREEN))
	# odds
	var odds := UiKit.label(_odds_text(), UiKit.XS, UiKit.MUTED)
	odds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(odds)
	if e.pets.is_empty():
		list.add_child(UiKit.label("No pets yet. Shuck oysters to find pearls!", UiKit.S))
		return
	# owned: grouped counts with fuse
	var counts := {}
	for p in e.pets:
		counts[p] = int(counts.get(p, 0)) + 1
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	list.add_child(grid)
	for i in e.pets.size():
		var pid := str(e.pets[i])
		var pd := Catalog.pet(pid)
		var idx := i
		var rar: Dictionary = Catalog.RARITIES[int(pd.rarity)]
		var b := UiKit.button("", func() -> void: Game.toggle_pet(idx), UiKit.S, UiKit.BORDER)
		b.custom_minimum_size = Vector2(470, 64)
		b.add_theme_color_override("font_color", rar.color)
		b.add_theme_color_override("font_hover_color", rar.color)
		grid.add_child(b)
		refreshers.append(func() -> void:
			if idx >= Game.empire.pets.size():
				return
			var on := Game.empire.equipped.has(idx)
			b.text = "%s%s  [%s]  x%s" % ["[ON] " if on else "", pd.name, rar.name, Num.short(float(pd.mult))]
			UiKit.paint(b, UiKit.GREEN if on else UiKit.BORDER))
	var fuse_row := UiKit.hbox(8)
	list.add_child(fuse_row)
	for pid in counts.keys():
		if int(counts[pid]) >= 3 and int(Catalog.pet(str(pid)).rarity) < Catalog.RARITIES.size() - 1:
			var fid := str(pid)
			fuse_row.add_child(UiKit.button("Fuse three %s" % Catalog.pet(fid).name, func() -> void: Game.fuse(fid), UiKit.S, UiKit.PURPLE))

func _odds_text() -> String:
	var lines: Array[String] = []
	for c in Catalog.CLAMS:
		var total := 0.0
		for w in c.weights:
			total += float(w)
		var parts: Array[String] = []
		for i in Catalog.PETS.size():
			var w := float(c.weights[i])
			if w > 0.0:
				parts.append("%s %s%%" % [Catalog.PETS[i].name, String.num(w / total * 100.0, 2)])
		lines.append("%s: %s" % [c.name, ", ".join(parts)])
	return "\n".join(lines)

func _reshell() -> void:
	header.text = "Pearl merchant"
	sub.text = "Sell the whole operation for a Golden Shell. The cost grows x6 each time."
	var lose := UiKit.label("You LOSE:  cash, upgrades, crew + training, robots, zones.", UiKit.S, UiKit.CREAM)
	list.add_child(lose)
	var keep := UiKit.label("You KEEP:  pets, pearls, Golden Shells, your rank.   Each Golden Shell: +50% cash forever.", UiKit.S, UiKit.GREEN)
	keep.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(keep)
	var row := _row("Golden Shells", UiKit.GOLD)
	var prog := UiKit.bar(UiKit.GOLD, 8)
	(row.v as VBoxContainer).add_child(prog)
	var b := _buy_button(row, func() -> void:
		if Game.reshell():
			close())
	b.custom_minimum_size = Vector2(300, 80)
	refreshers.append(func() -> void:
		var e := Game.empire
		row.title.text = "Golden Shells: %d  (x%s cash)" % [e.shells, Num.short(e.shell_mult())]
		row.desc.text = "Earned this run: %s / %s" % [Num.cash(e.lifetime), Num.cash(e.reshell_cost())]
		prog.set_value(e.lifetime / maxf(1.0, e.reshell_cost()))
		b.text = "Re-Shell" if e.can_reshell() else "Not yet"
		UiKit.paint(b, UiKit.GOLD if e.can_reshell() else UiKit.MUTED)
		b.disabled = not e.can_reshell())

func _map() -> void:
	header.text = "Travel"
	sub.text = ""
	# One click reveals today's value, oyster and hp for every beach.
	var show := {"on": false}
	var details: Array[Label] = []
	var toggle := UiKit.button("Beach details ▸", func() -> void: pass, UiKit.XS, UiKit.BTN)
	toggle.custom_minimum_size = Vector2(170, 32)
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	list.add_child(toggle)
	toggle.pressed.connect(func() -> void:
		show.on = not show.on
		toggle.text = "Beach details ▾" if show.on else "Beach details ▸"
		for d in details:
			d.visible = show.on)
	for i in Catalog.ZONES.size():
		var z := Catalog.zone(i)
		var zi := i
		var row := _row(str(z.name), z.accent)
		details.append(row.desc)
		row.desc.visible = false
		var b := _travel_button(row, func() -> void:
			var e := Game.empire
			if e.can_enter(zi):
				teleport.emit(zi)
				close()
			else:
				Game.unlock_zone(zi))
		refreshers.append(func() -> void:
			var e := Game.empire
			row.desc.text = "%s  ·  %s per meat  ·  %s hp" % [z.oyster, Num.cash(float(z.value)), Num.short(float(z.hp))]
			if e.can_enter(zi):
				b.text = "GO"
				b.disabled = false
				UiKit.paint(b, UiKit.GREEN)
			elif zi == e.zones_unlocked:
				b.text = "Unlock   %s" % Num.cash(e.zone_cost(zi))
				b.disabled = e.cash < e.zone_cost(zi) or not e.between_days()
				UiKit.paint(b, UiKit.ORANGE)
			else:
				b.text = "Locked"
				b.disabled = true)

## "Working: Kelp Forest 8/8 · Rocky Point 3/6" (best beach first), or where the next hire goes.
func _where(e: Empire, id: String) -> String:
	var asg: Array = e.assignment()[id]
	var parts: Array[String] = []
	for z in range(e.zones_unlocked - 1, -1, -1):
		if int(asg[z]) > 0:
			parts.append("%s %d/%d" % [Catalog.zone(z).name, int(asg[z]), e.slots(z, id)])
	if parts.is_empty():
		return "Next hire works %s" % Catalog.zone(e.best_zone()).name
	var s := "Working: " + "  ·  ".join(parts)
	if e.free_slots(id) <= 0 and e.zones_unlocked < Catalog.ZONES.size():
		s += "   (open %s for more slots)" % Catalog.zone(e.zones_unlocked).name
	return s

# ------------------------------------------------------------------ the shark (dawn briefing)
func _shark() -> void:
	var e := Game.empire
	header.text = ("Dawn, day %d" % e.day) if e.phase == "prep" else ("Day %d" % e.day)
	sub.text = "You owe a loan shark %s. Every nightfall he takes his payment out of your bank. Come up short and he breaks your knees (the run ends). Pay it all back to win." % Num.cash(Catalog.LOAN_TOTAL)
	var due_row := _row("Tonight's payment", UiKit.RED)
	var loan_bar := UiKit.bar(UiKit.GOLD, 8)
	(due_row.v as VBoxContainer).add_child(loan_bar)
	refreshers.append(func() -> void:
		var em := Game.empire
		due_row.title.text = "Tonight he wants %s" % Num.cash(em.debt_due())
		var paid := Catalog.LOAN_TOTAL - em.loan_left
		due_row.desc.text = "Loan left: %s of %s  ·  paid back %s\nTomorrow: about %s.  A day lasts %s." % [Num.cash(em.loan_left), Num.cash(Catalog.LOAN_TOTAL), Num.cash(paid), Num.cash(maxf(Catalog.debt(em.day + 1), maxf(em.haul_floor, floor((em.day_hand + em.day_crew) * Catalog.SHARK_SHARE)))), Num.duration(Catalog.DAY_SECONDS)]
		loan_bar.set_value(clampf(paid / Catalog.LOAN_TOTAL, 0.0, 1.0)))
	_section("PAY EXTRA OFF THE LOAN (dawn only)")
	var pay := UiKit.hbox(10)
	list.add_child(pay)
	for share in [0.25, 0.5, 1.0]:
		var s: float = share
		var b := UiKit.button("", func() -> void: Game.pay_loan(floor(Game.empire.cash * s)), UiKit.S, UiKit.GOLD)
		b.custom_minimum_size = Vector2(250, 50)
		spend_buttons.append(b)
		pay.add_child(b)
		refreshers.append(func() -> void:
			var amt := minf(floor(Game.empire.cash * s), Game.empire.loan_left)
			b.text = "Pay %s   %s" % ["all" if s >= 1.0 else "%d%%" % int(s * 100.0), Num.cash(amt)]
			b.disabled = amt <= 0.0)
	_section("TODAY'S SHENANIGANS")
	if e.hazards.is_empty():
		var calm := UiKit.label("A quiet day. Suspiciously quiet." if e.day >= Catalog.HAZARD_FROM else "Nothing's going wrong yet. Trouble starts around day %d." % Catalog.HAZARD_FROM, UiKit.XS, UiKit.MUTED)
		list.add_child(calm)
	for i in e.hazards.size():
		var idx := i
		var h: Dictionary = e.hazards[i]
		var d := Catalog.hazard(str(h.id))
		var row := _row(str(d.name), d.color)
		row.desc.text = e.hazard_text(h)
		row.desc.add_theme_color_override("font_color", UiKit.CREAM)
		if e.hazard_payable(h) or bool(h.get("paid", false)):
			var b := _buy_button(row, func() -> void: Game.pay_hazard(idx))
			refreshers.append(func() -> void:
				var em := Game.empire
				if idx >= em.hazards.size():
					return
				var hh: Dictionary = em.hazards[idx]
				if bool(hh.get("paid", false)):
					b.text = "Resolved"
					b.disabled = true
					row.title.text = "%s  (sorted)" % d.name
				else:
					var c := em.hazard_fix_cost(hh)
					b.text = "%s  %s" % ["Pizza" if str(hh.id) == "strike" else "Repair", Num.cash(c)]
					b.disabled = em.cash < c)
	var odds := UiKit.label("", UiKit.XS, UiKit.MUTED)
	list.add_child(odds)
	refreshers.append(func() -> void:
		var em := Game.empire
		odds.text = "Odds of trouble tomorrow: %d%%.   Best run: %d days  ·  Run #%d%s" % [int(Catalog.hazard_chance(em.day + 1) * 100.0), em.best_day, em.runs, ("  ·  Loans cleared: %d" % em.wins) if em.wins > 0 else ""])
	if e.phase == "prep":
		var go := UiKit.button("", func() -> void: start_day.emit(), UiKit.S, UiKit.GREEN)
		go.custom_minimum_size = Vector2(0, 70)
		list.add_child(UiKit.spacer(0, 6))
		list.add_child(go)
		refreshers.append(func() -> void:
			go.text = "Start day %d" % Game.empire.day)

# ------------------------------------------------------------------ beaches (crew placement)
func _beaches() -> void:
	var e := Game.empire
	header.text = "Beach assignments"
	sub.text = "Assign crews at dawn. Unassigned workers fill your most valuable beach first."
	var top := UiKit.hbox(10)
	list.add_child(top)
	var idle_lbl := UiKit.label("", UiKit.S, UiKit.SAND)
	idle_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	idle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(idle_lbl)
	var auto := UiKit.button("Auto-place all", func() -> void: Game.alloc_reset(), UiKit.S, UiKit.BLUE)
	auto.custom_minimum_size = Vector2(220, 46)
	spend_buttons.append(auto)
	top.add_child(auto)
	refreshers.append(func() -> void:
		var em := Game.empire
		var parts: Array[String] = []
		for c in Catalog.CREW:
			var n := em.idle(str(c.id))
			if n > 0:
				parts.append("%d %s%s" % [n, c.name, "" if n == 1 else "s"])
		idle_lbl.text = ("Idle (not placed): " + ", ".join(parts)) if not parts.is_empty() else "Everyone has a beach."
		auto.disabled = not em.shop_open() or em.alloc.is_empty())
	if e.crew.is_empty():
		list.add_child(UiKit.label("No crew yet. Hire some in CREW at dawn.", UiKit.S, UiKit.MUTED))
	for zi in range(e.zones_unlocked - 1, -1, -1):
		var z := Catalog.zone(zi)
		var row := _row(str(z.name), z.accent)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 14)
		flow.add_theme_constant_override("v_separation", 6)
		(row.v as VBoxContainer).add_child(flow)
		var zone_i: int = zi
		refreshers.append(func() -> void:
			var em := Game.empire
			var flags: Array[String] = []
			if em.flooded(zone_i):
				flags.append("King Tide: flooded")
			var rt := em.hazard_of("redtide")
			if not rt.is_empty() and int(rt.zone) == zone_i:
				flags.append("Red Tide: half price")
			row.title.text = str(z.name) + (("   ·   " + "  ·  ".join(flags)) if not flags.is_empty() else "")
			row.title.add_theme_color_override("font_color", UiKit.RED if not flags.is_empty() else UiKit.CREAM)
			row.desc.text = "%s  ·  %s per meat today  ·  crew bring in about %s / min" % [z.oyster, Num.cash(em.zone_value(zone_i)), Num.cash(_zone_income(em, zone_i) * 60.0)])
		for c in Catalog.CREW:
			var id := str(c.id)
			if e.owned(id) <= 0:
				continue
			var cell := UiKit.hbox(4)
			flow.add_child(cell)
			var who := UiKit.label(str(c.name), UiKit.XS, UiKit.CREAM)
			cell.add_child(who)
			var minus := UiKit.button("-", func() -> void: Game.alloc_move(id, zone_i, -1), UiKit.S, UiKit.RED)
			minus.custom_minimum_size = Vector2(38, 34)
			spend_buttons.append(minus)
			cell.add_child(minus)
			var count := UiKit.label("", UiKit.XS, UiKit.SAND)
			count.custom_minimum_size = Vector2(54, 0)
			count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell.add_child(count)
			var plus := UiKit.button("+", func() -> void: Game.alloc_move(id, zone_i, 1), UiKit.S, UiKit.GREEN)
			plus.custom_minimum_size = Vector2(38, 34)
			spend_buttons.append(plus)
			cell.add_child(plus)
			refreshers.append(func() -> void:
				var em := Game.empire
				var n := int(em.assignment()[id][zone_i])
				var cap := em.slots(zone_i, id)
				count.text = "%d/%d" % [n, cap]
				minus.disabled = n <= 0
				plus.disabled = n >= cap or em.owned(id) <= 0)

## Rough crew cash per second on one beach (its bottleneck × today's value × multipliers).
func _zone_income(e: Empire, z: int) -> float:
	var asg := e.assignment()
	var flow := minf(e.role_rate("catch", z, asg), minf(e.role_rate("shuck", z, asg), e.role_rate("sell", z, asg)))
	return flow * e.zone_value(z) * e.cash_mult()
