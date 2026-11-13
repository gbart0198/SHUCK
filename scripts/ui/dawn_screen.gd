extends Control
class_name DawnScreen
## Dawn, between days: the only time you can spend. Laid out like a card-game shop: a sidebar with
## the essentials (day, tonight's payment, bank, today's trouble, START DAY) and a few tabs of cards.
## One number per card, one line of effect, click to buy. The HUD is hidden while this is up.

signal start_day

const TABS := [["gear", "GEAR", UiKit.BLUE], ["crew", "CREW", UiKit.ORANGE], ["beaches", "BEACHES", UiKit.GREEN], ["pets", "PETS", UiKit.PINK], ["reshell", "RE-SHELL", UiKit.GOLD]]
const CARD_W := 250.0

var tab := "gear"
var refreshers: Array[Callable] = []
var tab_buttons: Dictionary = {}
var grid: HFlowContainer
var blurb: Label
var day_lbl: Label
var due_lbl: Label
var bank_lbl: Label
var loan_lbl: Label
var loan_bar: UiKit.Bar
var trouble: VBoxContainer
var go_b: Button
var pay_half: Button
var pay_all: Button
var shown_bank := -1.0
var refresh_t := 0.0
var _pet_count := -1
var _zones := -1
var _crew_sig := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.025, 0.035, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var root := UiKit.hbox(20)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 24
	root.offset_top = 24
	root.offset_right = -24
	root.offset_bottom = -24
	add_child(root)
	root.add_child(_build_sidebar())
	root.add_child(_build_shop())
	Game.changed.connect(_on_changed)
	show_tab(tab)

# ------------------------------------------------------------------ sidebar
func _build_sidebar() -> Control:
	var p := UiKit.panel(UiKit.PANEL, UiKit.BORDER)
	p.custom_minimum_size = Vector2(340, 0)
	var v := UiKit.vbox(10)
	p.add_child(v)
	var t := UiKit.tag("DAWN", UiKit.SAND, 15)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	day_lbl = UiKit.title("", 52, UiKit.CREAM)
	day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(day_lbl)
	due_lbl = _stat_box(v, "TONIGHT HE WANTS", UiKit.RED)
	bank_lbl = _stat_box(v, "YOUR BANK", UiKit.GOLD)
	var lv := UiKit.vbox(3)
	v.add_child(lv)
	loan_lbl = UiKit.label("", 14, UiKit.MUTED)
	loan_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(loan_lbl)
	loan_bar = UiKit.bar(UiKit.GOLD, 5)
	lv.add_child(loan_bar)
	var pay := UiKit.hbox(6)
	lv.add_child(pay)
	pay_half = UiKit.button("PAY HALF OFF", func() -> void: Game.pay_loan(floor(Game.empire.cash * 0.5)), 13, UiKit.BTN)
	pay_half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay.add_child(pay_half)
	pay_all = UiKit.button("PAY IT ALL", func() -> void: Game.pay_loan(Game.empire.cash), 13, UiKit.BTN)
	pay_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay.add_child(pay_all)
	v.add_child(UiKit.wave(UiKit.BORDER, 10))
	var tt := UiKit.tag("TODAY'S TROUBLE", UiKit.SAND, 13)
	v.add_child(tt)
	trouble = UiKit.vbox(6)
	trouble.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(trouble)
	_fill_trouble()
	go_b = UiKit.button("", func() -> void: start_day.emit(), 26, UiKit.GREEN)
	go_b.custom_minimum_size = Vector2(0, 84)
	v.add_child(go_b)
	return p

func _stat_box(parent: VBoxContainer, caption: String, color: Color) -> Label:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UiKit.style(Color(0.03, 0.06, 0.07, 0.9), color.darkened(0.45), 10, 2))
	parent.add_child(box)
	var v := UiKit.vbox(0)
	box.add_child(v)
	var c := UiKit.tag(caption, color.darkened(0.1), 12)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
	var l := UiKit.title("", 40, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	return l

func _fill_trouble() -> void:
	for c in trouble.get_children():
		trouble.remove_child(c)
		c.queue_free()
	var e := Game.empire
	if e.hazards.is_empty():
		var calm := UiKit.label("A quiet day. Suspiciously quiet." if e.day >= Catalog.HAZARD_FROM else "Nothing yet. Trouble starts around day %d." % Catalog.HAZARD_FROM, 15, UiKit.MUTED)
		calm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		trouble.add_child(calm)
		return
	for i in e.hazards.size():
		var idx := i
		var h: Dictionary = e.hazards[i]
		var d := Catalog.hazard(str(h.id))
		var tile := PanelContainer.new()
		var st := UiKit.style(Color(0.03, 0.06, 0.07, 0.9), (d.color as Color).darkened(0.3), 8, 1)
		st.border_width_left = 5
		tile.add_theme_stylebox_override("panel", st)
		trouble.add_child(tile)
		var tv := UiKit.vbox(2)
		tile.add_child(tv)
		var top := UiKit.hbox(6)
		tv.add_child(top)
		var n := UiKit.tag(str(d.name), d.color, 14)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(n)
		var txt := UiKit.label(e.hazard_text(h), 13, UiKit.CREAM)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.custom_minimum_size = Vector2(290, 0)
		tv.add_child(txt)
		if e.hazard_payable(h) or bool(h.get("paid", false)):
			var b := UiKit.button("", func() -> void: Game.pay_hazard(idx), 13, UiKit.BTN_GOOD)
			b.custom_minimum_size = Vector2(0, 30)
			top.add_child(b)
			refreshers.append(func() -> void:
				var em := Game.empire
				if idx >= em.hazards.size():
					return
				var hh: Dictionary = em.hazards[idx]
				if bool(hh.get("paid", false)):
					b.text = "SORTED"
					b.disabled = true
				else:
					var c := em.hazard_fix_cost(hh)
					b.text = "%s %s" % ["PIZZA" if str(hh.id) == "strike" else "FIX", Num.cash(c)]
					b.disabled = em.cash < c)

# ------------------------------------------------------------------ shop
func _build_shop() -> Control:
	var p := UiKit.panel(Color(UiKit.PANEL, 0.9), UiKit.BORDER)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UiKit.vbox(10)
	p.add_child(v)
	var top := UiKit.hbox(8)
	v.add_child(top)
	for t in TABS:
		var id: String = t[0]
		var b := UiKit.button(t[1], func() -> void: show_tab(id), 18, t[2])
		b.custom_minimum_size = Vector2(150, 48)
		top.add_child(b)
		tab_buttons[id] = [b, t[2]]
	blurb = UiKit.label("", 15, UiKit.MUTED)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(blurb)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		pad.add_theme_constant_override(side, 10)
	scroll.add_child(pad)
	grid = HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	pad.add_child(grid)
	return p

func show_tab(id: String) -> void:
	tab = id
	for k in tab_buttons.keys():
		var tb: Button = tab_buttons[k][0]
		UiKit.paint(tb, UiKit.GOLD if k == id else tab_buttons[k][1])
	refreshers.clear()
	for c in grid.get_children():
		grid.remove_child(c)
		c.queue_free()
	_fill_trouble()
	var e := Game.empire
	_pet_count = e.pets.size()
	_zones = e.zones_unlocked
	_crew_sig = _sig(e)
	match id:
		"gear": _gear()
		"crew": _crew()
		"beaches": _beaches()
		"pets": _pets()
		"reshell": _reshell()
	_refresh()

func _process(dt: float) -> void:
	refresh_t -= dt
	if refresh_t <= 0.0:
		refresh_t = 0.25
		_refresh()
	var e := Game.empire
	shown_bank = e.cash if shown_bank < 0.0 else lerpf(shown_bank, e.cash, clampf(dt * 10.0, 0.0, 1.0))
	if absf(shown_bank - e.cash) < 0.5:
		shown_bank = e.cash
	bank_lbl.text = Num.cash(shown_bank)

func _on_changed() -> void:
	var e := Game.empire
	# the set of cards changes when crew types, beaches or pets change: rebuild, otherwise refresh
	if e.pets.size() != _pet_count or e.zones_unlocked != _zones or _sig(e) != _crew_sig:
		show_tab(tab)
	else:
		_refresh()

func _sig(e: Empire) -> String:
	var parts: Array[String] = []
	for c in Catalog.CREW:
		parts.append(str(e.owned(str(c.id)) > 0))
	return ",".join(parts) + str(e.lab) + str(e.hazards.size())

func _refresh() -> void:
	var e := Game.empire
	day_lbl.text = "DAY %d" % e.day
	due_lbl.text = Num.cash(e.debt_due())
	var paid := Catalog.LOAN_TOTAL - e.loan_left
	loan_lbl.text = "Loan left %s of %s" % [Num.cash(e.loan_left), Num.cash(Catalog.LOAN_TOTAL)]
	loan_bar.set_value(clampf(log(1.0 + paid) / log(1.0 + Catalog.LOAN_TOTAL), 0.0, 1.0))
	pay_half.disabled = e.cash < 1.0
	pay_all.disabled = e.cash < 1.0
	go_b.text = "START DAY %d" % e.day
	(tab_buttons["reshell"][0] as Button).visible = e.can_reshell() or e.shells > 0
	for r in refreshers:
		r.call()

# ------------------------------------------------------------------ cards
## A card: colored header band with the name, a big number, a line of detail, and a footer
## (price tag, or buttons). Returns {card, big, line, foot}.
func _card(title: String, color: Color, height := 230.0) -> Dictionary:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(CARD_W, height)
	card.add_theme_stylebox_override("panel", UiKit.style(UiKit.PANEL_LIGHT, color.darkened(0.35), 12, 2))
	grid.add_child(card)
	var v := UiKit.vbox(6)
	card.add_child(v)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", UiKit.style(color.darkened(0.55), color.darkened(0.3), 8, 1))
	v.add_child(band)
	var nm := UiKit.title(title, 21, color.lightened(0.25))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	band.add_child(nm)
	var big := UiKit.title("", 38, UiKit.CREAM)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(big)
	var line := UiKit.label("", 14, UiKit.MUTED)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(line)
	var foot := UiKit.vbox(5)
	v.add_child(foot)
	card.mouse_entered.connect(func() -> void: _hover(card, true))
	card.mouse_exited.connect(func() -> void: _hover(card, false))
	card.resized.connect(func() -> void: card.pivot_offset = card.size * 0.5)
	return {"card": card, "name": nm, "big": big, "line": line, "foot": foot}

func _hover(card: Control, on: bool) -> void:
	var tw := card.create_tween()
	tw.tween_property(card, "scale", Vector2.ONE * (1.035 if on else 1.0), 0.09)

func _pop(card: Control) -> void:
	var tw := card.create_tween()
	tw.tween_property(card, "scale", Vector2.ONE * 1.08, 0.06)
	tw.tween_property(card, "scale", Vector2.ONE, 0.12)

## A card you click anywhere to buy, with a price tag at the bottom.
func _buy_card(title: String, color: Color, buy: Callable) -> Dictionary:
	var c := _card(title, color)
	var tag := UiKit.button("", func() -> void: _try(c.card, buy), 20, UiKit.BTN_GOOD)
	tag.custom_minimum_size = Vector2(0, 44)
	(c.foot as VBoxContainer).add_child(tag)
	(c.card as Control).gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not tag.disabled:
			_try(c.card, buy))
	c["tag"] = tag
	return c

func _try(card: Control, buy: Callable) -> void:
	if bool(buy.call()):
		_pop(card)

## Price tag state: shows the price, greys the card out when you can't afford it.
func _price(c: Dictionary, cost: float, can: bool, text := "") -> void:
	var tag: Button = c.tag
	tag.text = text if text != "" else Num.cash(cost)
	tag.disabled = not can
	(c.card as Control).modulate = Color(1, 1, 1, 1.0 if can else 0.6)

func _gear() -> void:
	blurb.text = "Tools for your own two hands. Click a card to buy a level."
	for u in Catalog.UPGRADES:
		var id := str(u.id)
		var c := _buy_card(str(u.name), UiKit.BLUE, func() -> bool: return Game.buy_upgrade(id))
		refreshers.append(func() -> void:
			var e := Game.empire
			c.big.text = "Lv %d" % e.level(id)
			c.line.text = "%s\n%s" % [u.desc, _effect(id)]
			if e.upgrade_maxed(id):
				_price(c, 0.0, false, "MAXED")
			else:
				_price(c, e.upgrade_cost(id), e.cash >= e.upgrade_cost(id)))

func _effect(id: String) -> String:
	var lv := Game.empire.level(id)
	match id:
		"rake": return "hit %s → %s" % [Num.short(Catalog.rake_damage(lv)), Num.short(Catalog.rake_damage(lv + 1))]
		"bucket": return "holds %d → %d" % [Catalog.bucket_capacity(lv), Catalog.bucket_capacity(lv + 1)]
		"knife": return "stab %s → %s" % [Num.short(Catalog.knife_damage(lv)), Num.short(Catalog.knife_damage(lv + 1))]
		"quality": return "price x%s → x%s" % [Num.short(Catalog.quality_mult(lv)), Num.short(Catalog.quality_mult(lv + 1))]
		"speed": return "speed %s → %s" % [Num.short(Catalog.walk_speed(lv)), Num.short(Catalog.walk_speed(lv + 1))]
		"luck": return "pearls %d%% → %d%%" % [int(Catalog.pearl_chance(lv) * 100.0), int(Catalog.pearl_chance(lv + 1) * 100.0)]
		"magnet": return "radius %s → %s" % [Num.short(Catalog.magnet_radius(lv)), Num.short(Catalog.magnet_radius(lv + 1))]
		"warehouse": return "holds %s → %s" % [Num.short(Catalog.storage_capacity(lv)), Num.short(Catalog.storage_capacity(lv + 1))]
	return ""

const ROLE_UNIT := {"catch": "raked/s", "shuck": "shucked/s", "sell": "sold/s"}

func _crew() -> void:
	var e := Game.empire
	blurb.text = "HIRE adds a worker (they go to your best beach with room). TRAIN makes every one of them faster."
	for c in Catalog.CREW:
		if bool(c.robot) and not e.lab:
			continue
		_crew_card(c)
	var robot_col := Color(0.3, 0.75, 0.78)
	if not e.lab:
		var lab := _buy_card("Robotics Lab", robot_col, func() -> bool: return Game.buy_lab())
		refreshers.append(func() -> void:
			lab.big.text = "LAB"
			lab.line.text = "Unlocks RakeBots, ShuckBot 3000s and Sell Drones"
			_price(lab, Catalog.ROBOTICS_LAB_COST, Game.empire.cash >= Catalog.ROBOTICS_LAB_COST))
	else:
		var fac := _buy_card("Mega-Factory", robot_col, func() -> bool: return Game.buy_factory())
		refreshers.append(func() -> void:
			var em := Game.empire
			fac.big.text = "Lv %d" % em.factory
			fac.line.text = "Doubles every robot\nnow x%s" % Num.short(em.robot_mult())
			_price(fac, em.factory_cost(), em.cash >= em.factory_cost()))

func _crew_card(cd: Dictionary) -> void:
	var id := str(cd.id)
	var robot := bool(cd.robot)
	var c := _card(str(cd.name), Color(0.3, 0.75, 0.78) if robot else UiKit.ORANGE, 260.0)
	var hire := UiKit.button("", func() -> void: _try(c.card, func() -> bool: return Game.hire(id)), 16, UiKit.BTN_GOOD)
	hire.custom_minimum_size = Vector2(0, 38)
	(c.foot as VBoxContainer).add_child(hire)
	var train := UiKit.button("", func() -> void: _try(c.card, func() -> bool: return Game.train(id)), 16, UiKit.BTN)
	train.custom_minimum_size = Vector2(0, 38)
	(c.foot as VBoxContainer).add_child(train)
	var word := "UPGRADE" if robot else "TRAIN"
	refreshers.append(func() -> void:
		var e := Game.empire
		var n := e.owned(id)
		c.big.text = "x%d" % n
		c.line.text = "%d / %d slots\n%s %s each  ·  Lv %d" % [n, e.total_slots(id), Num.short(e.unit_rate(id) * e.crew_mult()), ROLE_UNIT.get(str(cd.role), "/s"), e.train_level(id)]
		if e.free_slots(id) <= 0:
			hire.text = "BEACHES FULL"
			hire.disabled = true
		else:
			hire.text = "HIRE  %s" % Num.cash(e.hire_cost(id))
			hire.disabled = e.cash < e.hire_cost(id)
		if e.train_maxed(id):
			train.text = "%s MAXED" % word
			train.disabled = true
		elif n <= 0:
			train.text = word
			train.disabled = true
		else:
			train.text = "%s +25%%  %s" % [word, Num.cash(e.train_cost(id))]
			train.disabled = e.cash < e.train_cost(id)
		(c.card as Control).modulate = Color(1, 1, 1, 1.0 if not (hire.disabled and train.disabled) else 0.6))

func _beaches() -> void:
	var e := Game.empire
	blurb.text = "Put your crew to work where you want them. Anyone you don't place works the best beach first."
	for zi in range(e.zones_unlocked - 1, -1, -1):
		_beach_card(zi)
	if e.zones_unlocked < Catalog.ZONES.size():
		var nz := e.zones_unlocked
		var z := Catalog.zone(nz)
		var g := _buy_card(str(z.name), Color(0.45, 0.45, 0.42), func() -> bool: return Game.unlock_zone(nz))
		refreshers.append(func() -> void:
			var em := Game.empire
			g.big.text = "LOCKED"
			g.line.text = "%s\n%s per meat" % [z.oyster, Num.cash(float(z.value))]
			_price(g, em.zone_cost(nz), em.cash >= em.zone_cost(nz), "OPEN  %s" % Num.cash(em.zone_cost(nz))))
	if not e.alloc.is_empty():
		var auto := UiKit.button("AUTO-PLACE EVERYONE", func() -> void: Game.alloc_reset(), 16, UiKit.BTN)
		auto.custom_minimum_size = Vector2(CARD_W, 44)
		grid.add_child(auto)

func _beach_card(zi: int) -> void:
	var z := Catalog.zone(zi)
	var e := Game.empire
	var owned: Array = []
	for cd in Catalog.CREW:
		if e.owned(str(cd.id)) > 0:
			owned.append(cd)
	var c := _card(str(z.name), z.accent, 150.0 + 34.0 * float(owned.size()))
	for cd in owned:
		var id := str(cd.id)
		var row := UiKit.hbox(4)
		(c.foot as VBoxContainer).add_child(row)
		var who := UiKit.label(str(cd.name), 14, UiKit.CREAM)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(who)
		var minus := UiKit.button("-", func() -> void: Game.alloc_move(id, zi, -1), 16, UiKit.BTN)
		minus.custom_minimum_size = Vector2(32, 28)
		row.add_child(minus)
		var n := UiKit.label("", 14, UiKit.SAND)
		n.custom_minimum_size = Vector2(44, 0)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(n)
		var plus := UiKit.button("+", func() -> void: Game.alloc_move(id, zi, 1), 16, UiKit.BTN_GOOD)
		plus.custom_minimum_size = Vector2(32, 28)
		row.add_child(plus)
		refreshers.append(func() -> void:
			var em := Game.empire
			var k := int(em.assignment()[id][zi])
			var cap := em.slots(zi, id)
			n.text = "%d/%d" % [k, cap]
			minus.disabled = k <= 0
			plus.disabled = k >= cap)
	refreshers.append(func() -> void:
		var em := Game.empire
		var flag := ""
		if em.flooded(zi):
			flag = "FLOODED"
		else:
			var rt := em.hazard_of("redtide")
			if not rt.is_empty() and int(rt.zone) == zi:
				flag = "RED TIDE"
		c.big.text = Num.cash(em.zone_value(zi))
		c.big.add_theme_color_override("font_color", UiKit.RED if flag != "" else UiKit.CREAM)
		c.line.text = ("%s today" % flag) if flag != "" else "per meat"
		c.line.add_theme_color_override("font_color", UiKit.RED if flag != "" else UiKit.MUTED))

func _pets() -> void:
	var e := Game.empire
	blurb.text = "Crack Mystery Clams with pearls. Pets multiply ALL cash; up to %d follow you." % Catalog.PET_SLOTS
	for cl in Catalog.CLAMS:
		var cid := str(cl.id)
		var c := _buy_card(str(cl.name), UiKit.PINK if cid == "common" else (UiKit.PURPLE if cid == "rare" else UiKit.RED), func() -> bool: return Game.hatch(cid) != "")
		refreshers.append(func() -> void:
			var em := Game.empire
			c.big.text = "?"
			c.line.text = "you have %s pearls" % Num.short(float(em.pearls))
			_price(c, 0.0, em.pearls >= int(cl.cost), "%d PEARLS" % int(cl.cost)))
	var mine := _card("Your Pets", UiKit.PINK, 230.0)
	var best := UiKit.button("EQUIP BEST", func() -> void: Game.equip_best(), 16, UiKit.BTN_GOOD)
	best.custom_minimum_size = Vector2(0, 40)
	(mine.foot as VBoxContainer).add_child(best)
	refreshers.append(func() -> void:
		var em := Game.empire
		mine.big.text = "x%s" % Num.short(em.pet_mult())
		var names: Array[String] = []
		for i in em.equipped:
			if int(i) < em.pets.size():
				names.append(str(Catalog.pet(str(em.pets[int(i)])).name))
		mine.line.text = ("cash  ·  " + ", ".join(names)) if not names.is_empty() else "no pets yet"
		best.disabled = em.pets.is_empty())
	var counts := {}
	for p in e.pets:
		counts[p] = int(counts.get(p, 0)) + 1
	for pid in counts.keys():
		if int(counts[pid]) >= 3 and int(Catalog.pet(str(pid)).rarity) < Catalog.RARITIES.size() - 1:
			var fid := str(pid)
			var f := UiKit.button("FUSE 3x %s" % Catalog.pet(fid).name, func() -> void: Game.fuse(fid), 15, UiKit.PURPLE)
			f.custom_minimum_size = Vector2(CARD_W, 44)
			grid.add_child(f)

func _reshell() -> void:
	blurb.text = "Sell the whole operation to the Pearl Merchant for a Golden Shell: +50% cash forever. The run starts over on day 1."
	var c := _buy_card("Golden Shell", UiKit.GOLD, func() -> bool: return Game.reshell())
	refreshers.append(func() -> void:
		var em := Game.empire
		c.big.text = "%d" % em.shells
		c.line.text = "cash x%s now\nearned this run %s / %s" % [Num.short(em.shell_mult()), Num.short(em.lifetime), Num.short(em.reshell_cost())]
		_price(c, em.reshell_cost(), em.can_reshell(), "RE-SHELL" if em.can_reshell() else "NOT YET"))
