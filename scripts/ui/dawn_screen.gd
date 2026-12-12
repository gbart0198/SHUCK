extends Control
class_name DawnScreen
## Dawn, between days: the only time you can spend. On the left the shark's IOU is clipped to a
## board (what he wants tonight, what you have, the harbor report). On the right the stalls'
## chalkboard, with every purchase hanging on a kraft price tag. The HUD is hidden while this is up.

signal start_day
signal walk          # leave the clipboard and shop at the stalls

const TABS := [["beaches", "Crew", UiKit.GREEN]]
const CARD_W := 238.0
const GOOD_INK := Color("35603f")
const SHARK_NOTES := ["Tick tock, shucker.", "Don't make me come down there.", "Interest never sleeps.", "Nice knees. Shame if...", "I can smell the oysters from here.", "Pay up and nobody gets hurt.", "Big day. Don't blow it."]

var tab := "beaches"
var refreshers: Array[Callable] = []
var tab_buttons: Dictionary = {}
var grid: HFlowContainer
var heading: Label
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
var plan_lbl: Label
var order_lbl: Label
var confirm_until := 0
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
	dim.color = Color(0.01, 0.025, 0.035, 0.34)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var e := Game.empire
	if e.day == 1 and e.cash == 0.0 and e.pets.is_empty() and e.pearls == 0 and e.shells == 0:
		_first_light()
		set_process(false)
		return
	var root := UiKit.hbox(22)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 26
	root.offset_top = 18
	root.offset_right = -26
	root.offset_bottom = -22
	add_child(root)
	root.add_child(_build_sidebar())
	root.add_child(_build_shop())
	Game.changed.connect(_on_changed)
	Game.pet_hatched.connect(func(id: String) -> void:
		var pet := Catalog.pet(id)
		blurb.text = "%s hatched! Equip it for +%d%% on sales." % [pet.name, roundi((float(pet.mult) - 1.0) * 100.0)])
	show_tab(tab)

# ------------------------------------------------------------------ the IOU
## Nothing to buy on the very first morning: just the shark's note.
func _first_light() -> void:
	var sheet := UiKit.paper(34)
	sheet.custom_minimum_size = Vector2(520, 0)
	UiKit.anchor(sheet, Control.PRESET_CENTER, Vector2(-260, 0))
	sheet.grow_vertical = Control.GROW_DIRECTION_BOTH
	sheet.rotation = deg_to_rad(-1.2)
	add_child(sheet)
	var v := UiKit.vbox(10)
	sheet.add_child(v)
	var head := UiKit.hbox(12)
	v.add_child(head)
	var face := UiKit.creditor(96)
	face.custom_minimum_size = Vector2(104, 96)
	head.add_child(face)
	var hv := UiKit.vbox(-4)
	hv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hv)
	hv.add_child(UiKit.title("I.O.U.", UiKit.L, UiKit.INK))
	hv.add_child(UiKit.tag("ONE TRILLION DOLLARS   ·   PAYABLE NIGHTLY", UiKit.INK_SOFT, 13))
	v.add_child(UiKit.rule(Color(UiKit.INK, 0.25)))
	var story := UiKit.note("I'll take %s by sundown. You've got four minutes on the clock. Don't waste 'em." % Num.cash(Game.empire.debt_due()), 30, UiKit.RUST)
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.custom_minimum_size.x = 450
	v.add_child(story)
	var sig := UiKit.note("— the Shark", 28, UiKit.RUST)
	sig.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(sig)
	var how := UiKit.note("Rake oysters  →  shuck at the bench  →  sell on the dock", 26, UiKit.INK)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(how)
	go_b = UiKit.button("Head to the beach", func() -> void: start_day.emit(), UiKit.M, UiKit.GREEN)
	go_b.custom_minimum_size.y = 64
	v.add_child(go_b)
	_drop.call_deferred(sheet, -1.2)

func _drop(c: Control, angle: float) -> void:
	UiKit.drop_in(c, Vector2(0, 90), angle)
	Sfx.play("thud", -12.0, 1.3)

func _build_sidebar() -> Control:
	var board := PanelContainer.new()
	board.add_theme_stylebox_override("panel", UiKit.box("clipboard", Vector4(26, 26, 26, 26), Vector4(16, 26, 18, 20)))
	board.custom_minimum_size = Vector2(392, 0)
	var stack := UiKit.vbox(-26)
	board.add_child(stack)
	var clip := TextureRect.new()
	clip.texture = load("res://art/ui/clip.svg")
	clip.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	clip.custom_minimum_size = Vector2(0, 40)
	clip.z_index = 2
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(clip)
	var sheet := UiKit.paper(22)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.add_child(sheet)
	var v := UiKit.vbox(6)
	sheet.add_child(v)
	v.add_child(UiKit.spacer(0, 8))
	var head := UiKit.hbox(8)
	v.add_child(head)
	head.add_child(UiKit.title("I.O.U.", 44, UiKit.INK))
	head.add_child(UiKit.spacer())
	day_lbl = UiKit.note("", 36, UiKit.INK)
	day_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	head.add_child(day_lbl)
	v.add_child(UiKit.rule(Color(UiKit.INK, 0.3)))
	due_lbl = _stat_box(v, "Owed tonight", UiKit.RUST)
	bank_lbl = _stat_box(v, "In your bank", UiKit.MONEY_INK)
	plan_lbl = UiKit.note("", 26, GOOD_INK)
	v.add_child(plan_lbl)
	var note := UiKit.note(SHARK_NOTES[Game.empire.day % SHARK_NOTES.size()] + "   — S.", 26, UiKit.RUST)
	note.rotation = deg_to_rad(-2.5)
	v.add_child(note)
	var lv := UiKit.vbox(3)
	v.add_child(lv)
	loan_lbl = UiKit.label("", UiKit.XS, UiKit.INK_SOFT)
	lv.add_child(loan_lbl)
	loan_bar = UiKit.bar(UiKit.MONEY_INK, 5)
	lv.add_child(loan_bar)
	var pay := UiKit.hbox(6)
	lv.add_child(pay)
	pay_half = UiKit.button("Pay half surplus", func() -> void: Game.pay_loan(floor(_surplus() * 0.5)), UiKit.XS, UiKit.BTN)
	pay_half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay.add_child(pay_half)
	pay_all = UiKit.button("Pay surplus", func() -> void: Game.pay_loan(Game.empire.loan_left if Game.empire.cash >= Game.empire.loan_left else _surplus()), UiKit.XS, UiKit.BTN)
	pay_all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pay.add_child(pay_all)
	v.add_child(UiKit.spacer(0, 4))
	v.add_child(UiKit.tag("HARBOR REPORT", UiKit.INK_SOFT, 13))
	trouble = UiKit.vbox(6)
	trouble.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(trouble)
	var ticket := UiKit.kraft(14)
	ticket.rotation = deg_to_rad(1.4)
	v.add_child(ticket)
	var tv := UiKit.vbox(0)
	ticket.add_child(tv)
	tv.add_child(UiKit.tag("KITCHEN ORDER", UiKit.INK_SOFT, 12))
	order_lbl = UiKit.note("", 25, UiKit.INK)
	order_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tv.add_child(order_lbl)
	v.add_child(UiKit.spacer(0, 4))
	var stalls := UiKit.button("Walk the stalls", func() -> void: walk.emit(), UiKit.S + 2, UiKit.BTN)
	stalls.custom_minimum_size = Vector2(0, 44)
	v.add_child(stalls)
	go_b = UiKit.button("", func() -> void: start_day.emit(), UiKit.M, UiKit.GREEN)
	go_b.custom_minimum_size = Vector2(0, 56)
	v.add_child(go_b)
	return board

func _surplus() -> float:
	return maxf(0.0, Game.empire.cash - Game.empire.debt_due())

func _stat_box(parent: VBoxContainer, caption: String, color: Color) -> Label:
	var row := UiKit.hbox(6)
	parent.add_child(row)
	var c := UiKit.note(caption, 28, UiKit.INK)
	c.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(c)
	var dots := UiKit.label("", UiKit.XS, Color(UiKit.INK, 0.35))
	dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dots.clip_text = true
	dots.text = " . . . . . . . . . . . . . . . . . . . . . . . ."
	dots.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(dots)
	var amount := UiKit.title("", 32, color)
	row.add_child(amount)
	return amount

func _fill_trouble() -> void:
	for c in trouble.get_children():
		trouble.remove_child(c)
		c.queue_free()
	var e := Game.empire
	if e.hazards.is_empty():
		trouble.add_child(UiKit.note("Calm seas today.", 25, UiKit.INK_SOFT))
		return
	for i in e.hazards.size():
		var idx := i
		var h: Dictionary = e.hazards[i]
		var d := Catalog.hazard(str(h.id))
		var tv := UiKit.vbox(-2)
		trouble.add_child(tv)
		var top := UiKit.hbox(6)
		tv.add_child(top)
		var n := UiKit.title(str(d.name), 21, UiKit.INK)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(n)
		var txt := UiKit.note(e.hazard_text(h), 23, UiKit.INK_SOFT)
		txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		txt.custom_minimum_size = Vector2(300, 0)
		tv.add_child(txt)
		if e.hazard_payable(h) or bool(h.get("paid", false)):
			var b := UiKit.button("", func() -> void: Game.pay_hazard(idx), UiKit.XS, UiKit.BTN)
			b.custom_minimum_size = Vector2(0, 30)
			top.add_child(b)
			refreshers.append(func() -> void:
				var em := Game.empire
				if idx >= em.hazards.size():
					return
				var hh: Dictionary = em.hazards[idx]
				if bool(hh.get("paid", false)):
					b.text = "Sorted"
					b.disabled = true
				else:
					var c := em.hazard_fix_cost(hh)
					b.text = "%s %s" % ["Pizza" if str(hh.id) == "strike" else "Repair", Num.cash(c)]
					b.disabled = em.cash < c)

# ------------------------------------------------------------------ the chalkboard
func _build_shop() -> Control:
	var v := UiKit.vbox(-6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := UiKit.hbox(4)
	top.add_child(UiKit.spacer(18, 0))
	top.get_child(0).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(top)
	for t in TABS:
		var id: String = t[0]
		var b := UiKit.button(str(t[1]), func() -> void: show_tab(id), UiKit.S, t[2])
		b.custom_minimum_size = Vector2(118, 46)
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		top.add_child(b)
		tab_buttons[id] = [b, t[2]]
	top.visible = TABS.size() > 1
	var p := UiKit.panel()
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(p)
	var inner := UiKit.vbox(4)
	p.add_child(inner)
	heading = UiKit.title("", 44, UiKit.CREAM)
	inner.add_child(heading)
	blurb = UiKit.note("", 27, UiKit.SAND)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inner.add_child(blurb)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.add_child(scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		pad.add_theme_constant_override(side, 12)
	scroll.add_child(pad)
	grid = HFlowContainer.new()
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 26)
	pad.add_child(grid)
	return v

func show_tab(id: String) -> void:
	if grid == null:
		return
	confirm_until = 0
	tab = id
	for k in tab_buttons.keys():
		var tb: Button = tab_buttons[k][0]
		UiKit.tab_style(tb, k == id)
	heading.text = "Crew on the Coast"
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
	return ",".join(parts) + str(e.lab) + str(e.hazards.size()) + str(e.alloc.is_empty())

func _refresh() -> void:
	var e := Game.empire
	day_lbl.text = "Day %d" % e.day
	due_lbl.text = Num.cash(e.debt_due())
	var paid := Catalog.LOAN_TOTAL - e.loan_left
	plan_lbl.text = "Still short %s. Earn it today." % Num.cash(e.debt_short()) if e.debt_short() > 0 else "Covered, with %s to spare." % Num.cash(_surplus())
	plan_lbl.add_theme_color_override("font_color", UiKit.RUST if e.debt_short() > 0 else GOOD_INK)
	order_lbl.text = "%d hand-shucked meat  →  %s tip" % [Catalog.ORDER_SIZE, Num.cash(e.order_tip())]
	loan_lbl.text = "Still owed in total: %s" % Num.cash(e.loan_left)
	loan_bar.set_value(clampf(paid / Catalog.LOAN_TOTAL, 0.0, 1.0))
	pay_half.get_parent().visible = e.cash >= e.loan_left or _surplus() >= 1000000.0
	pay_half.disabled = _surplus() < 2.0
	pay_all.disabled = _surplus() < 1.0 and e.cash < e.loan_left
	pay_all.text = "Clear the loan" if e.cash >= e.loan_left else "Pay surplus"
	UiKit.paint(pay_all, UiKit.RED if e.cash >= e.loan_left else UiKit.BTN)
	due_lbl.tooltip_text = "The higher of the daily minimum or 12% of your best sales day. Weddings add 35%."
	go_b.text = "Start day %d" % e.day
	for r in refreshers:
		r.call()

# ------------------------------------------------------------------ price tags
## A kraft tag hung on a string: art or a big number, the name, one handwritten line, and a
## footer (price, or buttons). Returns {card, big, line, foot}.
func _card(title: String, _color: Color, height := 230.0, stamp := "") -> Dictionary:
	var card := PanelContainer.new()
	var illustrated := stamp != ""
	card.custom_minimum_size = Vector2(CARD_W, 290 if illustrated else height)
	card.add_theme_stylebox_override("panel", UiKit.kraft_box(18))
	card.rotation = deg_to_rad([-1.2, 0.8, -0.4, 1.3, -0.9][grid.get_child_count() % 5])
	grid.add_child(card)
	var v := UiKit.vbox(2)
	card.add_child(v)
	var hole := TagHole.new()
	hole.custom_minimum_size = Vector2(0, 16)
	v.add_child(hole)
	var nm := UiKit.title(title, 26, UiKit.INK)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var big := UiKit.tag("", UiKit.INK_SOFT, 13) if illustrated else UiKit.title("", UiKit.M, UiKit.INK)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if illustrated:
		var art := TextureRect.new()
		art.texture = load("res://art/gear/%s.svg" % stamp)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size.y = 74
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(art)
		v.add_child(nm)
		v.add_child(big)
	else:
		v.add_child(nm)
		v.add_child(big)
	var line := UiKit.note("", 25, UiKit.INK_SOFT)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(line)
	var foot := UiKit.vbox(5)
	v.add_child(foot)
	card.mouse_entered.connect(func() -> void: _hover(card, true))
	card.mouse_exited.connect(func() -> void: _hover(card, false))
	card.resized.connect(func() -> void: card.pivot_offset = Vector2(card.size.x * 0.5, 0))
	return {"card": card, "name": nm, "big": big, "line": line, "foot": foot}

## Hovered tags swing on their string.
func _hover(card: Control, on: bool) -> void:
	var rest: float = card.get_meta("rest", card.rotation)
	card.set_meta("rest", rest)
	var tw := card.create_tween()
	if on:
		tw.tween_property(card, "rotation", rest + deg_to_rad(3.0), 0.09)
		tw.tween_property(card, "rotation", rest - deg_to_rad(1.5), 0.12)
	tw.tween_property(card, "rotation", rest, 0.15)

## Bought: the tag jerks and a SOLD stamp lands on it.
func _pop(card: Control) -> void:
	var tw := card.create_tween()
	tw.tween_property(card, "position:y", card.position.y + 6.0, 0.05)
	tw.tween_property(card, "position:y", card.position.y, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var s := UiKit.stamp("SOLD", UiKit.RUST, 40)
	add_child(s)
	s.reset_size()
	s.global_position = card.global_position + card.size * 0.5 - s.size * 0.5
	UiKit.thump(s, -9.0)
	Sfx.play("stamp", -6.0, randf_range(0.9, 1.05))
	var fade := s.create_tween()
	fade.tween_interval(0.55)
	fade.tween_property(s, "modulate:a", 0.0, 0.25)
	fade.tween_callback(s.queue_free)

## A card you click anywhere to buy, with a price tag at the bottom.
func _buy_card(title: String, color: Color, buy: Callable, stamp := "") -> Dictionary:
	var c := _card(title, color, 230.0, stamp)
	var tag := UiKit.button("", func() -> void: _try(c.card, buy), 24, UiKit.BTN_GOOD)
	tag.add_theme_color_override("font_color", UiKit.GOLD)
	tag.add_theme_color_override("font_hover_color", UiKit.GOLD)
	tag.custom_minimum_size = Vector2(0, 46)
	(c.foot as VBoxContainer).add_child(tag)
	(c.card as Control).gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not tag.disabled:
			_try(c.card, buy))
	c["tag"] = tag
	return c

func _try(card: Control, buy: Callable) -> void:
	if bool(buy.call()) and is_instance_valid(card) and card.is_inside_tree():
		_pop(card)

## Price tag state: shows the price, fades the tag when you can't afford it.
func _price(c: Dictionary, cost: float, can: bool, text := "") -> void:
	var tag: Button = c.tag
	tag.text = text if text != "" else Num.cash(cost)
	tag.disabled = not can
	(c.card as Control).modulate = Color(1, 1, 1, 1.0) if can else Color(0.86, 0.84, 0.8, 1.0)

## The punched hole and string at the top of a price tag.
class TagHole extends Control:
	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 7)
		draw_line(c, c + Vector2(0, -34), Color("d8c7a0"), 2.0, true)
		draw_circle(c, 6.5, Color("8d6a40"))
		draw_circle(c, 4.2, Color("2b2118"))

func _gear() -> void:
	blurb.text = "Spend from your bank before the tide comes in. Upgrades last the whole run."
	for u in Catalog.UPGRADES:
		var id := str(u.id)
		var c := _buy_card(str(u.name), UiKit.BLUE, func() -> bool: return Game.buy_upgrade(id), id)
		refreshers.append(func() -> void:
			var e := Game.empire
			c.big.text = "LEVEL %d" % e.level(id)
			c.line.text = str(u.desc) if e.upgrade_maxed(id) else _effect(id)
			c.card.tooltip_text = str(u.desc)
			if e.upgrade_maxed(id):
				_price(c, 0.0, false, "Maxed")
			else:
				_price(c, e.upgrade_cost(id), e.cash >= e.upgrade_cost(id)))

func _effect(id: String) -> String:
	var lv := Game.empire.level(id)
	match id:
		"rake": return "Damage %s → %s" % [Num.short(Catalog.rake_damage(lv)), Num.short(Catalog.rake_damage(lv + 1))]
		"bucket": return "Carry %d → %d oysters" % [Catalog.bucket_capacity(lv), Catalog.bucket_capacity(lv + 1)]
		"knife": return "Damage %s → %s" % [Num.short(Catalog.knife_damage(lv)), Num.short(Catalog.knife_damage(lv + 1))]
		"quality": return "Value ×%s → ×%s" % [Num.short(Catalog.quality_mult(lv)), Num.short(Catalog.quality_mult(lv + 1))]
		"speed": return "Speed %s → %s" % [Num.short(Catalog.walk_speed(lv)), Num.short(Catalog.walk_speed(lv + 1))]
		"luck": return "Pearl chance %d%% → %d%%" % [int(Catalog.pearl_chance(lv) * 100.0), int(Catalog.pearl_chance(lv + 1) * 100.0)]
		"magnet": return "Reach %s → %s m" % [Num.short(Catalog.magnet_radius(lv)), Num.short(Catalog.magnet_radius(lv + 1))]
		"warehouse": return "Storage %s → %s" % [Num.short(Catalog.storage_capacity(lv)), Num.short(Catalog.storage_capacity(lv + 1))]
	return ""

const ROLE_UNIT := {"catch": "raked/s", "shuck": "shucked/s", "sell": "sold/s"}

func _crew() -> void:
	var e := Game.empire
	blurb.text = "Pair Deckhands with Shuckers. A Coordinator sells for you."
	for c in Catalog.CREW:
		if bool(c.robot) and not e.lab:
			continue
		_crew_card(c)
	var robot_col := Color(0.3, 0.75, 0.78)
	if not e.lab:
		var lab := _buy_card("Robotics Lab", robot_col, func() -> bool: return Game.buy_lab())
		refreshers.append(func() -> void:
			lab.big.text = "New tech"
			lab.line.text = "Unlocks RakeBots, ShuckBot 3000s and Sell Drones"
			_price(lab, Catalog.ROBOTICS_LAB_COST, Game.empire.cash >= Catalog.ROBOTICS_LAB_COST))
	else:
		var fac := _buy_card("Mega-Factory", robot_col, func() -> bool: return Game.buy_factory())
		refreshers.append(func() -> void:
			var em := Game.empire
			fac.big.text = "Level %d" % em.factory
			fac.line.text = "Doubles every robot\nnow x%s" % Num.short(em.robot_mult())
			_price(fac, em.factory_cost(), em.cash >= em.factory_cost()))

func _crew_card(cd: Dictionary) -> void:
	var id := str(cd.id)
	var robot := bool(cd.robot)
	var c := _card(str(cd.name), Color(0.3, 0.75, 0.78) if robot else UiKit.ORANGE, 260.0)
	var hire := UiKit.button("", func() -> void: _try(c.card, func() -> bool: return Game.hire(id)), 16, UiKit.BTN_GOOD)
	hire.custom_minimum_size = Vector2(0, 38)
	var hires := UiKit.hbox(4)
	(c.foot as VBoxContainer).add_child(hires)
	hire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hires.add_child(hire)
	var bulk := UiKit.button("×5", func() -> void: _try(c.card, func() -> bool: return Game.hire(id, 5)), 16, UiKit.BTN_GOOD)
	hires.add_child(bulk)
	var train := UiKit.button("", func() -> void: _try(c.card, func() -> bool: return Game.train(id)), 16, UiKit.BTN)
	train.custom_minimum_size = Vector2(0, 38)
	(c.foot as VBoxContainer).add_child(train)
	var word := "Upgrade" if robot else "Train"
	refreshers.append(func() -> void:
		var e := Game.empire
		var n := e.owned(id)
		c.big.text = "%d hired" % n
		c.line.text = "%d / %d slots\n%s %s each  ·  Lv %d" % [n, e.total_slots(id), Num.short(e.unit_rate(id) * e.crew_mult()), ROLE_UNIT.get(str(cd.role), "/s"), e.train_level(id)]
		bulk.visible = id != "coordinator" and e.free_slots(id) >= 5 and e.cash >= e.batch_hire_cost(id, 5)
		bulk.tooltip_text = "Hire 5 for %s" % Num.cash(e.batch_hire_cost(id, 5))
		if e.free_slots(id) <= 0:
			hire.text = "Beaches full"
			hire.disabled = true
		else:
			hire.text = "Hire   %s" % Num.cash(e.hire_cost(id))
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
		(c.card as Control).modulate = Color(1, 1, 1, 1.0 if not (hire.disabled and train.disabled) else 0.86))

func _beaches() -> void:
	var e := Game.empire
	blurb.text = "Place your crew for the day. Anyone you leave unplaced works the best beach. Tools, crew and pets are sold at the stalls on the dock."
	if e.zones_unlocked < Catalog.ZONES.size():
		var nz := e.zones_unlocked
		var z := Catalog.zone(nz)
		var g := _buy_card(str(z.name), Color(0.45, 0.45, 0.42), func() -> bool: return Game.unlock_zone(nz))
		refreshers.append(func() -> void:
			var em := Game.empire
			g.big.text = "Gate locked"
			g.line.text = "%s\n%s per meat" % [z.oyster, Num.cash(float(z.value))]
			_price(g, em.zone_cost(nz), em.cash >= em.zone_cost(nz), "Open   %s" % Num.cash(em.zone_cost(nz))))
	for zi in range(e.zones_unlocked - 1, -1, -1):
		_beach_card(zi)
	if not e.alloc.is_empty():
		var auto := UiKit.button("Auto-place everyone", func() -> void: Game.alloc_reset(), 16, UiKit.BTN)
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
		var who := UiKit.note(str(cd.name), 23, UiKit.INK)
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(who)
		var minus := UiKit.button("-", func() -> void: Game.alloc_move(id, zi, -1), 16, UiKit.BTN)
		minus.custom_minimum_size = Vector2(32, 28)
		row.add_child(minus)
		var n := UiKit.label("", UiKit.XS, UiKit.INK)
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
			plus.disabled = k >= cap or k >= em.owned(id))
	refreshers.append(func() -> void:
		var em := Game.empire
		var flag := ""
		if em.flooded(zi):
			flag = "Flooded"
		else:
			var rt := em.hazard_of("redtide")
			if not rt.is_empty() and int(rt.zone) == zi:
				flag = "Red Tide"
		c.big.text = Num.cash(em.zone_value(zi))
		c.big.add_theme_color_override("font_color", UiKit.RUST if flag != "" else UiKit.INK)
		c.line.text = ("%s today" % flag) if flag != "" else "per meat"
		c.line.add_theme_color_override("font_color", UiKit.RUST if flag != "" else UiKit.INK_SOFT))

func _pets() -> void:
	var e := Game.empire
	blurb.text = "Spend pearls to hatch a companion. Equip up to %d to boost your sales." % Catalog.PET_SLOTS
	for cl in Catalog.CLAMS:
		var cid := str(cl.id)
		var c := _buy_card(str(cl.name), UiKit.PINK if cid == "common" else (UiKit.PURPLE if cid == "rare" else UiKit.RED), func() -> bool: return Game.hatch(cid) != "")
		refreshers.append(func() -> void:
			var em := Game.empire
			c.big.text = "Mystery pet"
			c.line.text = "%s pearls in your pouch" % Num.short(float(em.pearls))
			_price(c, 0.0, em.pearls >= int(cl.cost), "%d pearls" % int(cl.cost)))
	var mine := _card("Your Pets", UiKit.PINK, 230.0)
	var best := UiKit.button("Equip best", func() -> void: Game.equip_best(), 16, UiKit.BTN_GOOD)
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
	var c := _buy_card("Golden Shell", UiKit.GOLD, func() -> bool:
		if Time.get_ticks_msec() < confirm_until:
			return Game.reshell()
		confirm_until = Time.get_ticks_msec() + 4000
		_refresh()
		return false)
	refreshers.append(func() -> void:
		var em := Game.empire
		c.big.text = "%d" % em.shells
		c.line.text = "cash x%s now\nearned this run %s / %s" % [Num.short(em.shell_mult()), Num.short(em.lifetime), Num.short(em.reshell_cost())]
		_price(c, em.reshell_cost(), em.can_reshell(), ("Reset the run?" if Time.get_ticks_msec() < confirm_until else "Re-Shell") if em.can_reshell() else "Not yet"))
