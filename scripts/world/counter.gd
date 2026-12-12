extends RefCounted
class_name Counter
## Stocks the HQ counters (and Old Gus's table) with things you buy by looking at them.
## Each item gets: a little model, a price tag, an info card and what a press does.
## Purchases still go through the Game.* wrappers, so dawn-only rules, sounds and toasts hold.

static var table: GambleUI          # set while you're seated at Old Gus's table

const GAME_NAMES := {"dice": "Shoot Dice", "war": "War", "blackjack": "Blackjack"}
const GAME_BLURBS := {"dice": "Pass-line craps against Gus.", "war": "High card wins. Ties go to war.", "blackjack": "Beat Gus to 21 without going over."}
const ACT_HELP := {"stand": "Keep your hand. Gus plays his.", "double": "Double the bet, take exactly one more card.", "surrender": "Give up half your bet and walk away.", "war": "Double the bet and turn another card each."}
const ROLE_UNIT := {"catch": "raked/s", "shuck": "shucked/s", "sell": "sold/s"}

# ------------------------------------------------------------------ helpers
static func _priced(title: String, sub: String, lines: Array, cost: float, can_afford: bool, act := "Buy", alt := "") -> Dictionary:
	var e := Game.empire
	var open := e.shop_open()
	return {"title": title, "sub": sub, "lines": lines, "price": Num.cash(cost), "tag": Num.cash(cost),
		"can": open and can_afford, "act": act if open else "", "alt": alt if open else "",
		"note": "" if open else "Look only while you work. The stalls sell at dawn."}

## Permanent gear: paid in scrip, only before a run. One press buys. Held repeat is
## disabled in Avatar before a run, so keeping a finger down can not spend twice.
static func _permanent(title: String, sub: String, lines: Array, cost: int, can_afford: bool, act := "Buy") -> Dictionary:
	var e := Game.empire
	var tag := "%d scrip" % cost
	if not e.shop_open():
		return {"title": title, "sub": sub, "lines": lines + ["%d scrip in your pouch" % e.scrip], "price": tag, "tag": tag,
			"can": false, "act": "", "alt": "", "note": "Look only while you work."}
	if not e.at_boathouse():
		return {"title": title, "sub": sub, "lines": lines + ["%d scrip in your pouch" % e.scrip], "price": tag, "tag": tag,
			"can": false, "act": "", "alt": "", "note": "Before a run only."}
	return {"title": title, "sub": sub, "lines": lines + ["%d scrip in your pouch" % e.scrip], "price": tag, "tag": tag,
		"can": can_afford, "act": act if can_afford else "", "alt": "",
		"note": "Permanent. Survives every run."}

static func _place(root: Node3D, item: ShopItem, x: float, refs: Dictionary, tagged := true) -> void:
	item.position = Vector3(x, 1.19, 0.62)
	item.scale = Vector3.ONE * 1.5
	root.add_child(item)
	if tagged:
		item.add_tag()
	if not refs.has("shop_items"):
		refs["shop_items"] = []
	refs.shop_items.append(item)

static func _row_x(i: int, n: int) -> float:
	return -1.38 + 2.76 * (float(i) + 0.5) / float(n)

# ------------------------------------------------------------------ booths
static func stock(root: Node3D, kind: String, refs: Dictionary) -> void:
	match kind:
		"shop": _tools(root, refs)
		"crew": _crew(root, refs)
		"pets": _pets(root, refs)
		"reshell": _reshell(root, refs)

static func _tools(root: Node3D, refs: Dictionary) -> void:
	var n := Catalog.UPGRADES.size()
	for i in n:
		var u: Dictionary = Catalog.UPGRADES[i]
		var id := str(u.id)
		var it := ShopItem.new().setup("shop", id, tool_model(id), Vector3(0.3, 0.3, 0.3))
		it.info_fn = func() -> Dictionary:
			var e := Game.empire
			if e.upgrade_maxed(id):
				return {"title": str(u.name), "sub": "LEVEL %d  ·  MAXED" % e.level(id), "lines": [str(u.desc), "Permanent. %d scrip in your pouch" % e.scrip], "price": "", "tag": "Maxed", "can": false, "act": "", "alt": ""}
			var cost := int(e.upgrade_cost(id))
			return _permanent(str(u.name), "LEVEL %d  ·  PERMANENT" % e.level(id), [str(u.desc), effect(id)], cost, e.scrip >= cost, "Buy")
		it.press_fn = func(_alt: bool) -> bool:
			if not Game.empire.at_boathouse():
				return false
			return Game.buy_upgrade(id)
		_place(root, it, _row_x(i, n), refs)

static func _crew(root: Node3D, refs: Dictionary) -> void:
	var list: Array = []
	for c in Catalog.CREW:
		if not bool(c.robot):
			list.append(c)
	list.append({"id": "lab"})
	for c in Catalog.CREW:
		if bool(c.robot):
			list.append(c)
	var n := list.size()
	for i in n:
		var cd: Dictionary = list[i]
		var id := str(cd.id)
		var it: ShopItem
		if id == "lab":
			it = ShopItem.new().setup("crew", "lab", blueprint_model(), Vector3(0.36, 0.22, 0.3))
			it.info_fn = func() -> Dictionary:
				var e := Game.empire
				if not e.lab:
					return _permanent("Robotics Lab", "BLUEPRINTS  ·  PERMANENT", ["Unlocks RakeBots, ShuckBot 3000s and Sell Drones.", "Hire robots at dawn with cash."], int(Catalog.ROBOTICS_LAB_COST), e.scrip >= int(Catalog.ROBOTICS_LAB_COST), "Build")
				if e.factory_maxed():
					return {"title": "Mega-Factory", "sub": "LEVEL %d  ·  MAXED" % e.factory, "lines": ["Doubles every robot's output.", "Robots now ×%s" % Num.short(e.robot_mult()), "Permanent. %d scrip in your pouch" % e.scrip], "price": "", "tag": "Maxed", "can": false, "act": "", "alt": ""}
				return _permanent("Mega-Factory", "LEVEL %d  ·  PERMANENT" % e.factory, ["Doubles every robot's output.", "Robots now ×%s" % Num.short(e.robot_mult())], int(e.factory_cost()), e.scrip >= int(e.factory_cost()), "Build")
			it.press_fn = func(_alt: bool) -> bool:
				if not Game.empire.at_boathouse():
					return false
				if Game.empire.lab:
					return Game.buy_factory()
				return Game.buy_lab()
		else:
			var robot := bool(cd.robot)
			it = ShopItem.new().setup("crew", id, crew_model(id), Vector3(0.3, 0.42, 0.3))
			it.show_fn = func() -> bool: return not robot or Game.empire.lab
			it.info_fn = func() -> Dictionary:
				var e := Game.empire
				var word := "Firmware" if robot else "Training"
				if e.at_boathouse():
					if robot and not e.lab:
						var tag0 := "%d scrip" % int(e.train_cost(id))
						return {"title": str(cd.name), "sub": "NEEDS THE LAB", "lines": [str(cd.desc), "Build the Robotics Lab first.", "%d scrip in your pouch" % e.scrip], "price": tag0, "tag": tag0,
							"can": false, "act": "", "alt": "", "note": "Before a run only."}
					if e.train_maxed(id):
						return {"title": str(cd.name), "sub": "%s  ·  MAXED" % word.to_upper(), "lines": [str(cd.desc), "%s ×%s each" % [ROLE_UNIT.get(str(cd.role), "/s"), Num.short(e.unit_rate(id) * e.crew_mult())], "Permanent. %d scrip in your pouch" % e.scrip], "price": "", "tag": "Maxed", "can": false, "act": "", "alt": ""}
					var cost := int(e.train_cost(id))
					var lines: Array = [str(cd.desc), "%s %s each  ·  %s level %d" % [Num.short(e.unit_rate(id) * e.crew_mult()), ROLE_UNIT.get(str(cd.role), "/s"), word, e.train_level(id)]]
					return _permanent(str(cd.name), "%s  ·  +25%% SPEED" % word.to_upper(), lines, cost, e.scrip >= cost, word)
				if not e.shop_open():
					var tag1 := Num.cash(e.hire_cost(id))
					var lines1: Array = [str(cd.desc), "%d hired  ·  %d / %d slots" % [e.owned(id), e.owned(id), e.total_slots(id)],
						"%s %s each" % [Num.short(e.unit_rate(id) * e.crew_mult()), ROLE_UNIT.get(str(cd.role), "/s")]]
					return {"title": str(cd.name), "sub": "HIRE  ·  LOOK ONLY", "lines": lines1, "price": tag1, "tag": tag1,
						"can": false, "act": "", "alt": "", "note": "Look only while you work."}
				var lines2: Array = [str(cd.desc), "%d hired  ·  %d / %d slots" % [e.owned(id), e.owned(id), e.total_slots(id)],
					"%s %s each  ·  %s level %d" % [Num.short(e.unit_rate(id) * e.crew_mult()), ROLE_UNIT.get(str(cd.role), "/s"), word, e.train_level(id)]]
				var full := e.free_slots(id) <= 0
				var d := _priced(str(cd.name), "HIRE  ·  " + ("SLOTS FULL" if full else Num.cash(e.hire_cost(id))), lines2, e.hire_cost(id), not full and e.cash >= e.hire_cost(id), "Hire")
				if full:
					d.tag = "Full"
				if robot and not e.lab:
					d.can = false
					d.act = ""
					d.note = "Needs the Robotics Lab."
				return d
			it.press_fn = func(alt: bool) -> bool:
				var e := Game.empire
				if e.at_boathouse():
					if alt:
						return false
					if Catalog.crew(id).get("robot", false) and not e.lab:
						return false
					return Game.train(id)
				if alt:
					return false
				return Game.hire(id)
		_place(root, it, _row_x(i, n), refs)

static func _pets(root: Node3D, refs: Dictionary) -> void:
	var tints := [Color("d9a3a8"), Color("a894c9"), Color("c8574a")]
	for i in Catalog.CLAMS.size():
		var cl: Dictionary = Catalog.CLAMS[i]
		var cid := str(cl.id)
		var m := MeshFactory.oyster(tints[i % 3], Color("f4e9d6"), false)
		m.scale = Vector3.ONE * (0.22 + i * 0.03)
		var it := ShopItem.new().setup("pets", cid, m, Vector3(0.3, 0.22, 0.3))
		it.info_fn = func() -> Dictionary:
			var e := Game.empire
			var tag := "%d pearls" % int(cl.cost)
			if not e.at_boathouse():
				var why := "Look only while you work." if not e.shop_open() else "Before a run only."
				return {"title": str(cl.name), "sub": "MYSTERY PET", "lines": ["Hatch a companion that multiplies every sale.", "%s pearls in your pouch" % Num.short(float(e.pearls))], "price": tag, "tag": tag,
					"can": false, "act": "", "alt": "", "note": why}
			return {"title": str(cl.name), "sub": "MYSTERY PET", "lines": ["Hatch a companion that multiplies every sale.", "%s pearls in your pouch" % Num.short(float(e.pearls))], "price": tag, "tag": tag,
				"can": e.pearls >= int(cl.cost), "act": "Hatch" if e.pearls >= int(cl.cost) else "", "alt": "", "note": "Fuse and equip here too."}
		it.press_fn = func(_alt: bool) -> bool:
			if not Game.empire.at_boathouse():
				return false
			var ok := Game.hatch(cid) != ""
			if ok:
				Game.equip_best()
			return ok
		_place(root, it, -1.3 + i * 0.62, refs)
	# the pets' cushion: see your team, fuse three of a kind (before a run only)
	var cushion := Node3D.new()
	cushion.add_child(MeshFactory.sphere(0.17, Color("8b4a56"), Vector3(0, 0.05, 0), Vector3(1.3, 0.35, 1.0)))
	cushion.add_child(MeshFactory.sphere(0.05, Color("e7c26a"), Vector3(0.12, 0.1, 0.05)))
	var perch := ShopItem.new().setup("pets", "team", cushion, Vector3(0.42, 0.18, 0.3))
	perch.info_fn = func() -> Dictionary:
		var e := Game.empire
		var names: Array[String] = []
		for k in e.equipped:
			if int(k) < e.pets.size():
				names.append(str(Catalog.pet(str(e.pets[int(k)])).name))
		var fuse := fusable()
		var lines: Array = [", ".join(names) if not names.is_empty() else "No pets yet.", "Sales ×%s" % Num.short(e.pet_mult())]
		if not e.at_boathouse():
			var why := "Look only while you work." if not e.shop_open() else "Before a run only."
			return {"title": "Your pets", "sub": "%d HATCHED" % e.pets.size(), "lines": lines, "price": "", "tag": "×%s" % Num.short(e.pet_mult()),
				"can": false, "act": "", "alt": "", "note": why}
		var can := fuse != ""
		return {"title": "Your pets", "sub": "%d HATCHED" % e.pets.size(), "lines": lines, "price": "", "tag": "×%s" % Num.short(e.pet_mult()),
			"can": can, "act": ("Fuse three %s" % Catalog.pet(fuse).name) if can else "", "alt": "", "note": "Free to fuse here."}
	perch.press_fn = func(_alt: bool) -> bool:
		if not Game.empire.at_boathouse():
			return false
		var f := fusable()
		if f == "":
			return false
		Game.fuse(f)
		Game.equip_best()
		return true
	_place(root, perch, 1.25, refs)

static func fusable() -> String:
	var e := Game.empire
	var counts := {}
	for p in e.pets:
		counts[p] = int(counts.get(p, 0)) + 1
	for pid in counts.keys():
		if int(counts[pid]) >= 3 and int(Catalog.pet(str(pid)).rarity) < Catalog.RARITIES.size() - 1:
			return str(pid)
	return ""

static func _reshell(root: Node3D, refs: Dictionary) -> void:
	var m := MeshFactory.oyster(Color("e9b949"), Color("fff1c4"), true)
	m.scale = Vector3.ONE * 0.36
	var it := ShopItem.new().setup("reshell", "shell", m, Vector3(0.5, 0.3, 0.4))
	it.info_fn = func() -> Dictionary:
		var e := Game.empire
		return _permanent("Golden Shell", "PERMANENT  ·  +50% CASH", ["Golden Shell: +50% cash forever.", "Shells %d  ·  cash ×%s" % [e.shells, Num.short(e.shell_mult())]], int(e.reshell_cost()), e.can_reshell(), "Buy")
	it.press_fn = func(_alt: bool) -> bool:
		if not Game.empire.at_boathouse():
			return false
		return Game.reshell()
	_place(root, it, 0.0, refs)

static func effect(id: String) -> String:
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

# ------------------------------------------------------------------ Old Gus's table
## Things on the felt: the two games, four chip stacks and the white flag for a War tie.
static func stock_table(gt: Node3D, refs: Dictionary) -> void:
	var top := 0.86
	var items := []
	var cup := Node3D.new()
	cup.add_child(MeshFactory.loft([[0, 0.07, 0.07], [0.15, 0.085, 0.085], [0.16, 0.09, 0.09]], Color("5a3a28"), Vector3.ZERO, Vector3.ZERO, 10))
	cup.add_child(MeshFactory.cylinder(0.08, 0.01, Color("2c1d14"), Vector3(0, 0.161, 0)))
	items.append(["dice", cup, Vector3(-0.78, top, -0.05), Vector3(0.24, 0.22, 0.24)])
	var deck := Node3D.new()
	for k in 5:
		deck.add_child(MeshFactory.box(Vector3(0.2, 0.008, 0.29), Color("7a2323") if k == 4 else Color("efe7d6"), Vector3(0, 0.004 + k * 0.009, 0), Vector3(0, k * 0.04, 0)))
	items.append(["war", deck, Vector3(0.8, top, -0.32), Vector3(0.26, 0.12, 0.32)])
	# blackjack: a wooden card shoe
	var shoe := Node3D.new()
	shoe.add_child(MeshFactory.box(Vector3(0.22, 0.1, 0.32), Color("5a3a28"), Vector3(0, 0.05, 0)))
	shoe.add_child(MeshFactory.box(Vector3(0.2, 0.06, 0.012), Color("efe7d6"), Vector3(0, 0.07, -0.16), Vector3(-0.5, 0, 0)))
	shoe.add_child(MeshFactory.box(Vector3(0.18, 0.01, 0.3), Color("2c1d14"), Vector3(0, 0.102, 0)))
	items.append(["blackjack", shoe, Vector3(0.8, top, 0.12), Vector3(0.26, 0.16, 0.36)])
	var shares := [0.1, 0.25, 0.5, 1.0]
	for i in 4:
		var stack := Node3D.new()
		for k in 2 + i * 2:
			stack.add_child(MeshFactory.cylinder(0.045, 0.016, [Color("e9e2d0"), Color("c8574a"), Color("3f6fa8"), Color("1f1f1f")][i], Vector3(randf_range(-0.004, 0.004), 0.009 + k * 0.017, 0)))
		items.append(["bet_%s" % shares[i], stack, Vector3(-0.27 + i * 0.18, top, -0.5), Vector3(0.12, 0.2, 0.12)])
	# wooden plaques for the other choices of the hand in play (Stand, Double down, Surrender...)
	for k in [1, 2]:
		var plaque := Node3D.new()
		plaque.add_child(MeshFactory.box(Vector3(0.2, 0.025, 0.1), Color("7a5232"), Vector3(0, 0.0125, 0)))
		items.append(["act_%d" % k, plaque, Vector3(-0.62 if k == 1 else 0.52, top, -0.5), Vector3(0.22, 0.08, 0.12)])
	for spec in items:
		var id := str(spec[0])
		var it := ShopItem.new().setup("gamble", id, spec[1], spec[3])
		it.position = spec[2]
		it.show_fn = func() -> bool: return table_shows(id)
		it.info_fn = func() -> Dictionary: return table_info(id)
		it.press_fn = func(_alt: bool) -> bool: return table_press(id)
		gt.add_child(it)
		if id.begins_with("act_"):
			it.add_tag()
		if not refs.has("table_items"):
			refs["table_items"] = []
		refs.table_items.append(it)

static func table_shows(id: String) -> bool:
	if table == null or not is_instance_valid(table):
		return false
	if id.begins_with("act_"):
		return table.game.actions(Game.empire.gamble_max() >= table.bet * 2.0).size() > int(id.trim_prefix("act_"))
	return true

static func table_info(id: String) -> Dictionary:
	var t := table
	if t == null or not is_instance_valid(t) or t.game == null:
		return {}
	var e := Game.empire
	if id.begins_with("bet_"):
		var k := float(id.trim_prefix("bet_"))
		var amount := floorf(e.gamble_max() * k)
		var label: String = {0.1: "A tenth", 0.25: "A quarter", 0.5: "Half", 1.0: "All in"}.get(k, "")
		var on := is_equal_approx(t.share, k)
		return {"title": str(label), "sub": "YOUR STAKE" + ("  ·  SET" if on else ""), "lines": ["of what you can bet today (%s)" % Num.cash(e.gamble_max())],
			"price": Num.cash(amount), "can": not t.game.busy and not on and amount >= 1.0, "act": "" if on or t.game.busy else "Stake it", "alt": ""}
	if id.begins_with("act_"):
		var acts_now: Array = t.game.actions(e.gamble_max() >= t.bet * 2.0)
		var k := int(id.trim_prefix("act_"))
		if k >= acts_now.size():
			return {}
		var label := str((acts_now[k] as Array)[1]).capitalize()
		return {"title": label, "sub": "YOUR MOVE", "lines": [ACT_HELP.get(str((acts_now[k] as Array)[0]), "")], "price": "", "tag": label,
			"can": not t.animating, "act": label, "alt": ""}
	var name: String = GAME_NAMES.get(id, id)
	var rules: String = t.game.rules() if t.game_id == id else str(GAME_BLURBS.get(id, ""))
	if t.game_id != id:
		return {"title": name, "sub": "GAME", "lines": [rules], "price": "", "can": not t.game.busy, "act": "" if t.game.busy else "Play this", "alt": ""}
	var acts: Array = t.game.actions(e.gamble_max() >= t.bet * 2.0)
	var first: Array = acts[0]
	var lines: Array = [rules, "Bet %s  ·  available %s" % [Num.cash(t.bet), Num.cash(e.gamble_max())]]
	return {"title": name, "sub": "ROUND IN PLAY" if t.game.busy else "YOUR GAME", "lines": lines, "price": Num.cash(t.bet),
		"can": not t.animating and (t.game.busy or t.bet >= 1.0), "act": str(first[1]).capitalize(), "alt": ""}

static func table_press(id: String) -> bool:
	var t := table
	if t == null or t.animating:
		return false
	if id.begins_with("bet_"):
		if t.game.busy:
			return false
		t.set_share(float(id.trim_prefix("bet_")))
		return true
	if id.begins_with("act_"):
		var acts_now: Array = t.game.actions(Game.empire.gamble_max() >= t.bet * 2.0)
		var k := int(id.trim_prefix("act_"))
		if k >= acts_now.size():
			return false
		t.play(str((acts_now[k] as Array)[0]))
		return true
	if t.game_id != id:
		if t.game.busy:
			return false
		t.pick_game(id)
		return true
	var acts: Array = t.game.actions(Game.empire.gamble_max() >= t.bet * 2.0)
	t.play(str((acts[0] as Array)[0]))
	return true

# ------------------------------------------------------------------ models
static func tool_model(id: String) -> Node3D:
	var n := Node3D.new()
	var wood := Color("8a5a35")
	var steel := Color("8fa1a3")
	match id:
		"rake":
			n.add_child(MeshFactory.cylinder(0.012, 0.42, wood, Vector3(0, 0.03, 0.04), Vector3(PI * 0.5, 0.6, 0)))
			var head := MeshFactory.box(Vector3(0.2, 0.02, 0.03), steel, Vector3(-0.12, 0.03, -0.1), Vector3(0, 0.6, 0))
			n.add_child(head)
		"bucket":
			n.add_child(MeshFactory.loft([[0, 0.07, 0.07], [0.15, 0.092, 0.092], [0.16, 0.097, 0.097]], Color("6f8f8a"), Vector3.ZERO, Vector3.ZERO, 12))
		"knife":
			var k := MeshFactory.knife(Color("c9d2d4"))
			k.rotation = Vector3(PI * 0.5, 0.4, 0)
			k.position = Vector3(0, 0.02, 0)
			k.scale = Vector3.ONE * 1.4
			n.add_child(k)
		"quality":
			n.add_child(MeshFactory.loft([[0, 0.06, 0.06], [0.14, 0.065, 0.065], [0.17, 0.035, 0.035], [0.2, 0.03, 0.03]], Color("c9824b"), Vector3.ZERO, Vector3.ZERO, 10))
			n.add_child(MeshFactory.box(Vector3(0.09, 0.06, 0.005), Color("efe4c8"), Vector3(0, 0.08, -0.064)))
		"speed":
			n.add_child(MeshFactory.loft([[0, 0.05, 0.11, -0.03], [0.05, 0.05, 0.1, -0.02], [0.14, 0.045, 0.05, 0.03]], Color("b34a33"), Vector3.ZERO, Vector3.ZERO, 8))
			n.add_child(MeshFactory.box(Vector3(0.1, 0.02, 0.23), Color("efe4c8"), Vector3(0, 0.01, -0.02)))
		"luck":
			n.add_child(MeshFactory.sphere(0.1, Color("6b2f45"), Vector3(0, 0.03, 0), Vector3(1.2, 0.35, 1.0)))
			var pearl := MeshFactory.pearl(Color("fbf6ec"), 0.045)
			pearl.position = Vector3(0, 0.09, 0)
			n.add_child(pearl)
		"magnet":
			for side: float in [-1, 1]:
				n.add_child(MeshFactory.box(Vector3(0.04, 0.14, 0.04), Color("c8402f"), Vector3(side * 0.05, 0.09, 0)))
				n.add_child(MeshFactory.box(Vector3(0.042, 0.035, 0.042), Color("c9d2d4"), Vector3(side * 0.05, 0.035, 0)))
			n.add_child(MeshFactory.box(Vector3(0.14, 0.04, 0.04), Color("c8402f"), Vector3(0, 0.16, 0)))
		"warehouse":
			var c := MeshFactory.crate(Vector3(0.22, 0.17, 0.18), Color("a77a4c"))
			c.position.y = 0.085
			n.add_child(c)
	return n

static func crew_model(id: String) -> Node3D:
	var n := Node3D.new()
	var fig: Node3D
	match id:
		"rakebot", "shuckbot":
			fig = Figures.robot(Color("8a7a52") if id == "rakebot" else Color("6c7a80"))
		"selldrone":
			fig = Figures.drone(Color("4d5a66"))
			fig.position.y = 0.18
		_:
			fig = Figures.person(id, 2)
	fig.scale = Vector3.ONE * 0.16
	fig.rotation.y = PI
	n.add_child(fig)
	# their contract, on a little clipboard
	n.add_child(MeshFactory.box(Vector3(0.12, 0.006, 0.16), Color("8a5d37"), Vector3(0.08, 0.003, -0.06), Vector3(0, 0.3, 0)))
	n.add_child(MeshFactory.box(Vector3(0.1, 0.004, 0.13), Color("efe4c8"), Vector3(0.08, 0.008, -0.06), Vector3(0, 0.3, 0)))
	return n

static func blueprint_model() -> Node3D:
	var n := Node3D.new()
	n.add_child(MeshFactory.box(Vector3(0.3, 0.004, 0.22), Color("2f5f8f"), Vector3(0, 0.002, 0)))
	n.add_child(MeshFactory.cylinder(0.03, 0.3, Color("2f5f8f"), Vector3(0, 0.03, 0.1), Vector3(0, 0, PI * 0.5)))
	for k in 3:
		n.add_child(MeshFactory.box(Vector3(0.18, 0.005, 0.006), Color("dfe8f0"), Vector3(-0.02, 0.006, -0.06 + k * 0.04)))
	return n