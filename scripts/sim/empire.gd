extends RefCounted
class_name Empire
## The whole simulator economy as one plain object. No nodes, no rendering:
## the game, the HUD and the headless tests all drive this.
##
## Pipeline:
##   you:   rake beds → bucket (oysters) → shuck bench → meat → sell pad → cash
##   crew:  deckhands/RakeBots → Dock Bin → shuckers/ShuckBots → Meat Crate → coordinators/Sell Drones → cash
## Selling on the pad also empties the Meat Crate, so early crew still pays before you hire a coordinator.

const SAVE_VERSION := 4

var rng := RandomNumberGenerator.new()

var cash := 0.0
var lifetime := 0.0          # sales this run
var scrip := 0               # permanent Boathouse wallet, never part of the shark's take
var run_scrip := 0           # already credited, not a second balance
var charter := "oyster"
var total_earned := 0.0      # all-time, drives your rank title
var pearls := 0
var pearl_frac := 0.0        # crew-found pearl fractions
var shells := 0              # permanent Golden Shells

var upgrades: Dictionary = {}
var zones_unlocked := 1
var crew: Dictionary = {}
var training: Dictionary = {}  # crew id -> training / firmware level (speed)
var lab := false
var factory := 0

var bag: Dictionary = {}     # zone index (String) -> oyster count
var meat_count := 0
var meat_value := 0.0        # base value of carried meat (multipliers apply on sell)
var shuck_hp := 0.0          # remaining hp of the oyster on the bench (0 = none started)
var shuck_zone := -1
var perfect_streak := 0
var rally_left := 0.0
var hand_delivered := 0
var haul_floor := 0.0
var final_report := {}
var table_forfeit := 0.0  # open bets are surrendered if the session closes

## Each beach has its own crew outpost: a Dock Bin and a Meat Crate (arrays indexed by zone).
var bins: Array = []
var bin_values: Array = []   # base value of the oysters in each bin (you can drop better ones in)
var crates: Array = []
var crate_values: Array = []

var pets: Array = []         # owned pet ids, duplicates allowed
var equipped: Array = []     # indices into pets

var event_id := ""
var event_left := 0.0
var event_timer := Catalog.EVENT_INTERVAL * 0.6

var stats: Dictionary = {"caught": 0, "shucked": 0, "perfect": 0, "pearls": 0, "sold": 0, "clams": 0, "reshells": 0}
var last_seen := 0.0

## "prep" on day 1 is the Boathouse before launch; later it's dawn between workdays.
## The loan shark run. phase: "prep" (clock stopped), "work" (the clock runs,
## shops shut), "over" (couldn't pay: knees broken), "won" (loan cleared).
var day := 1
var phase := "prep"
var day_left := Catalog.DAY_SECONDS
var loan_left := Catalog.LOAN_TOTAL
var day_hand := 0.0          # earned today by you (your meat at the sell dock)
var day_crew := 0.0          # earned today by the crew (crates, however they got sold)
var day_stolen := 0.0        # base value the gulls ran off with today
var day_gamble := 0.0       # won (+) or lost (-) at Old Gus's table today
var best_day := 0            # longest run ever (kept across runs)
var runs := 1
var wins := 0
## Today's shenanigans: [{id, zone, crew, paid}] (see Catalog.HAZARDS). Rolled at dawn.
var hazards: Array = []
## Manual crew placement: crew id -> Array[int] per zone. Types not in here use the default
## (best beach first). Owned workers not placed anywhere are idle.
var alloc: Dictionary = {}

func _init(seed_value := 0) -> void:
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	_reset_outposts()

func _reset_outposts() -> void:
	for a in [bins, bin_values, crates, crate_values]:
		a.resize(Catalog.ZONES.size())
		a.fill(0.0)

func bin_total() -> float:
	return _sum(bins)

func crate_total() -> float:
	return _sum(crates)

static func _sum(a: Array) -> float:
	var s := 0.0
	for v in a:
		s += float(v)
	return s

# ================================================================ queries
func level(id: String) -> int:
	return int(upgrades.get(id, 0))

func owned(id: String) -> int:
	return int(crew.get(id, 0))

func best_zone() -> int:
	return zones_unlocked - 1

func bag_count() -> int:
	var n := 0
	for k in bag.keys():
		n += int(bag[k])
	return n

func bag_capacity() -> int:
	return Catalog.bucket_capacity(level("bucket"))

func bag_full() -> bool:
	return bag_count() >= bag_capacity()

func storage_capacity() -> float:
	return Catalog.storage_capacity(level("warehouse"))

func rake_damage() -> float:
	return Catalog.rake_damage(level("rake"))

func knife_damage() -> float:
	return Catalog.knife_damage(level("knife"))

func walk_speed() -> float:
	return Catalog.walk_speed(level("speed"))

func magnet_radius() -> float:
	return Catalog.magnet_radius(level("magnet"))

func pearl_chance() -> float:
	var c := Catalog.pearl_chance(level("luck"))
	if event_id == "pearl_storm":
		c *= 5.0
	return minf(c, 0.9)

func pet_mult() -> float:
	var bonus := 0.0
	for i in equipped:
		if int(i) >= 0 and int(i) < pets.size():
			bonus += float(Catalog.pet(str(pets[int(i)])).get("mult", 1.0)) - 1.0
	return 1.0 + bonus

func shell_mult() -> float:
	return 1.0 + float(shells) * Catalog.RESHELL_BONUS

## Everything that multiplies cash on a sale.
func cash_mult() -> float:
	var m := Catalog.quality_mult(level("quality")) * shell_mult() * pet_mult()
	if event_id == "golden_tide":
		m *= 2.0
	return m

func crew_mult() -> float:
	var m := 1.0 + float(owned("coordinator")) * Catalog.COORDINATOR_BOOST
	if rally_left > 0.0:
		m *= Catalog.RALLY_MULT
	if event_id == "crew_coffee":
		m *= 3.0
	return m

func robot_mult() -> float:
	return pow(2.0, float(factory))

## How many of each crew type are working each beach. You can place them yourself at dawn (alloc);
## otherwise they fill the BEST unlocked beach first, up to its slots, then the next one down.
## (Anything left over, e.g. from an old save, crowds onto the best beach.)
## Returns id -> Array[int] indexed by zone.
func assignment() -> Dictionary:
	var out := {}
	for c in Catalog.CREW:
		var id := str(c.id)
		out[id] = _placed(id) if alloc.has(id) else _default_placement(id)
	return out

func _default_placement(id: String) -> Array:
	var per := _zeros()
	var left := owned(id)
	var z := best_zone()
	while z >= 0 and left > 0:
		var n := mini(left, slots(z, id))
		per[z] = n
		left -= n
		z -= 1
	per[best_zone()] = int(per[best_zone()]) + left
	return per

## The manual placement, cleaned up: only unlocked beaches, within slots, never more than owned.
func _placed(id: String) -> Array:
	var per := _zeros()
	var src: Array = alloc.get(id, [])
	var left := owned(id)
	for z in range(zones_unlocked - 1, -1, -1):
		var n := 0 if z >= src.size() else int(src[z])
		n = clampi(n, 0, mini(left, slots(z, id)))
		per[z] = n
		left -= n
	return per

static func _zeros() -> Array:
	var per: Array = []
	per.resize(Catalog.ZONES.size())
	per.fill(0)
	return per

## Workers of this type not placed on any beach (only happens with a manual allocation).
func idle(id: String) -> int:
	var n := owned(id)
	for v in assignment()[id]:
		n -= int(v)
	return maxi(0, n)

func is_manual(id: String) -> bool:
	return alloc.has(id)

## Dawn only: move one worker of this type onto (+1) or off (-1) a beach. +1 takes an idle worker,
## or else borrows one from the lowest other beach that has one. -1 leaves them idle.
func alloc_move(id: String, zone_i: int, delta: int) -> bool:
	if not between_days() or zone_i < 0 or zone_i >= zones_unlocked or Catalog.crew(id).is_empty():
		return false
	var per := (assignment()[id] as Array).duplicate()
	if delta < 0:
		if int(per[zone_i]) <= 0:
			return false
		per[zone_i] = int(per[zone_i]) - 1
	else:
		if int(per[zone_i]) >= slots(zone_i, id):
			return false
		var spare := owned(id)
		for v in per:
			spare -= int(v)
		if spare <= 0:
			var donor := -1
			for z in zones_unlocked:
				if z != zone_i and int(per[z]) > 0:
					donor = z
					break
			if donor < 0:
				return false
			per[donor] = int(per[donor]) - 1
		per[zone_i] = int(per[zone_i]) + 1
	alloc[id] = per
	return true

## Back to the default placement (best beach first) for one crew type, or every type with "".
func alloc_reset(id := "") -> bool:
	if not between_days():
		return false
	if id == "":
		alloc.clear()
	else:
		alloc.erase(id)
	return true

func zone_crew(zone_i: int, id: String) -> int:
	return int(assignment()[id][zone_i])

func slots(zone_i: int, id: String) -> int:
	return Catalog.crew_slots(zone_i, id)

## Beach slots for this crew type across every unlocked beach.
func total_slots(id: String) -> int:
	var n := 0
	for z in zones_unlocked:
		n += slots(z, id)
	return n

func free_slots(id: String) -> int:
	return maxi(0, total_slots(id) - owned(id))

func role_rate(role: String, zone_i := -1, asg: Dictionary = {}) -> float:
	if asg.is_empty():
		asg = assignment()
	if zone_i < 0:
		var all := 0.0
		for z in zones_unlocked:
			all += role_rate(role, z, asg)
		return all
	var r := 0.0
	for c in Catalog.CREW:
		if c.role != role:
			continue
		var n := int(asg[c.id][zone_i])
		if n <= 0:
			continue
		r += unit_rate(str(c.id)) * float(n) * hazard_mult(str(c.id), zone_i)
	return r * crew_mult()

# ================================================================ shenanigans
func has_hazard(id: String) -> bool:
	return not hazard_of(id).is_empty()

func hazard_of(id: String) -> Dictionary:
	for h in hazards:
		if str(h.id) == id:
			return h
	return {}

func flooded(zone_i: int) -> bool:
	var h := hazard_of("tide")
	return not h.is_empty() and int(h.zone) == zone_i

## How hard this crew type works on this beach today, after the day's trouble.
func hazard_mult(id: String, zone_i: int) -> float:
	var c := Catalog.crew(id)
	var m := 1.0
	for h in hazards:
		match str(h.id):
			"tide":
				if int(h.zone) == zone_i and str(c.role) != "sell":
					m = 0.0
			"strike":
				if str(h.crew) == id and not bool(h.paid):
					m = 0.0
			"rust":
				if bool(c.robot) and not bool(h.paid):
					m *= 0.5
			"hangover":
				if phase == "work" and day_left > Catalog.DAY_SECONDS * 2.0 / 3.0:
					m *= Catalog.HANGOVER_MULT
	return m

## Base value of one meat from this beach today (Red Tide halves it).
func zone_value(zone_i: int) -> float:
	var v := float(Catalog.zone(zone_i).value)
	var h := hazard_of("redtide")
	if not h.is_empty() and int(h.zone) == zone_i:
		v *= 0.5
	return v

## What it costs to make a payable hazard (strike, rust) go away at dawn.
func hazard_fix_cost(h: Dictionary) -> float:
	if charter == "dry" and str(h.id) in ["strike", "rust"]:
		return 0.0
	return maxf(25.0, floor(maxf(Catalog.debt(day), haul_floor) * Catalog.HAZARD_PAY))

func hazard_payable(h: Dictionary) -> bool:
	return str(h.id) in ["strike", "rust"] and not bool(h.get("paid", false))

func pay_hazard(i: int) -> bool:
	if not between_days() or i < 0 or i >= hazards.size():
		return false
	var h: Dictionary = hazards[i]
	if not hazard_payable(h):
		return false
	var c := hazard_fix_cost(h)
	if cash < c:
		return false
	cash -= c
	h["paid"] = true
	return true

## Roll today's trouble (called at dawn). Only picks trouble that can actually bite.
func roll_hazards() -> void:
	hazards.clear()
	if (zones_unlocked == 1 and crew.is_empty()) or rng.randf() >= Catalog.hazard_chance(day):
		return
	var count := 1
	while count < Catalog.hazard_max(day) and rng.randf() < Catalog.HAZARD_STACK:
		count += 1
	var guard := 0
	while hazards.size() < count and guard < 40:
		guard += 1
		var h := _pick_hazard()
		if not h.is_empty() and not has_hazard(str(h.id)):
			hazards.append(h)

func _pick_hazard() -> Dictionary:
	var pool: Array = []
	var humans: Array = []
	for c in Catalog.CREW:
		if not bool(c.robot) and owned(str(c.id)) > 0:
			humans.append(str(c.id))
	var robots := owned("rakebot") + owned("shuckbot") + owned("selldrone") > 0
	for h in Catalog.HAZARDS:
		var id := str(h.id)
		if id in ["redtide", "tide"] and zones_unlocked < 2:
			continue
		if id == "wedding" and (day < 5 or (zones_unlocked < 2 and day < 8)):
			continue
		if id == "strike" and humans.is_empty():
			continue
		if id == "rust" and not robots:
			continue
		if id in ["gulls", "hangover"] and crew.is_empty():
			continue
		pool.append(h)
	if pool.is_empty():
		return {}
	var total := 0.0
	for h in pool:
		total += float(h.weight)
	var roll := rng.randf() * total
	var pick: Dictionary = pool[pool.size() - 1]
	for h in pool:
		roll -= float(h.weight)
		if roll <= 0.0:
			pick = h
			break
	var out := {"id": str(pick.id), "zone": -1, "crew": "", "paid": false}
	match str(pick.id):
		"tide", "redtide":
			out.zone = rng.randi_range(0, zones_unlocked - 1)
		"strike":
			out.crew = humans[rng.randi() % humans.size()]
	return out

## "KING TIDE: Rocky Point is underwater..." for the HUD and the dawn briefing.
func hazard_text(h: Dictionary) -> String:
	var d := Catalog.hazard(str(h.id))
	var s := str(d.desc)
	match str(h.id):
		"tide", "redtide": s = s % str(Catalog.zone(int(h.zone)).name)
		"strike": s = s % str(Catalog.crew(str(h.crew)).name)
	return s

func train_level(id: String) -> int:
	return int(training.get(id, 0))

func train_mult(id: String) -> float:
	return Catalog.train_mult(train_level(id))

## One unit of this crew type, before the coordinator / coffee boost.
func unit_rate(id: String) -> float:
	var c := Catalog.crew(id)
	if c.is_empty():
		return 0.0
	return float(c.rate) * (robot_mult() if bool(c.robot) else 1.0) * train_mult(id)

func catch_rate() -> float:
	return role_rate("catch")

func shuck_rate() -> float:
	return role_rate("shuck")

func sell_rate() -> float:
	return role_rate("sell")

## Rough cash per second of the automated pipeline (bottleneck × value × multipliers).
func passive_income() -> float:
	var asg := assignment()
	var total := 0.0
	for z in zones_unlocked:
		var flow := minf(role_rate("catch", z, asg), minf(role_rate("shuck", z, asg), role_rate("sell", z, asg)))
		total += flow * zone_value(z)
	return total * cash_mult()

func rank() -> int:
	return Catalog.rank_index(total_earned)

func rank_name() -> String:
	return str(Catalog.RANKS[rank()].name)

func zone_hp(zone_i: int) -> float:
	return float(Catalog.zone(zone_i).hp)

func shuck_hp_max(zone_i: int) -> float:
	return float(Catalog.zone(zone_i).hp) * 1.5

func reshell_cost() -> float:
	return Catalog.reshell_cost(shells)

func can_reshell() -> bool:
	return at_boathouse() and scrip >= reshell_cost()

func zone_cost(i: int) -> float:
	return float(Catalog.zone(i).gate)

func can_enter(i: int) -> bool:
	return i < zones_unlocked

# ================================================================ your hands
## A raked oyster lands in the bucket. Returns false when the bucket is full.
func catch_oyster(zone_i: int) -> bool:
	if bag_full():
		return false
	var k := str(zone_i)
	bag[k] = int(bag.get(k, 0)) + 1
	stats["caught"] = int(stats.get("caught", 0)) + 1
	return true

func has_oysters() -> bool:
	return bag_count() > 0

func _top_zone_in_bag() -> int:
	var best := -1
	for k in bag.keys():
		if int(bag[k]) > 0:
			best = maxi(best, int(k))
	return best

## One stab at the bench. perfect = the timing ring was in the gold band.
## Consecutive PERFECT stabs build a streak (a miss resets it). The bigger the streak, the more
## oysters open at once when the one on the bench cracks (Catalog.streak_batch: x5 → 2, x10 → 4 ...),
## capped by how many of that oyster you actually carry.
## Returns {ok, opened, zone, hp, hp_max, value, pearl, perfect, streak, batch, count, tier_up}.
func shuck_hit(perfect := false) -> Dictionary:
	var out := {"ok": false, "opened": false, "zone": -1, "hp": 0.0, "hp_max": 1.0, "value": 0.0, "pearl": false, "perfect": perfect,
		"streak": perfect_streak, "batch": streak_batch(), "count": 0, "tier_up": false}
	if shuck_zone < 0:
		var z := _top_zone_in_bag()
		if z < 0:
			return out
		shuck_zone = z
		shuck_hp = shuck_hp_max(z)
	var before := streak_batch()
	perfect_streak = perfect_streak + 1 if perfect else 0
	stats["best_streak"] = maxi(int(stats.get("best_streak", 0)), perfect_streak)
	if phase == "work" and not crew.is_empty() and perfect and perfect_streak % Catalog.RALLY_STREAK == 0:
		rally_left = Catalog.RALLY_SECONDS
		out["rally"] = true
	out.streak = perfect_streak
	out.batch = streak_batch()
	out.tier_up = streak_batch() > before
	out.ok = true
	out.zone = shuck_zone
	out.hp_max = shuck_hp_max(shuck_zone)
	shuck_hp -= knife_damage() * (3.0 if perfect else 1.0)
	if perfect:
		stats["perfect"] = int(stats.get("perfect", 0)) + 1
	if shuck_hp > 0.0:
		out.hp = shuck_hp
		return out
	# opened: the whole stack cracks together
	var k := str(shuck_zone)
	var n := clampi(streak_batch(), 1, maxi(1, int(bag.get(k, 0))))
	bag[k] = maxi(0, int(bag.get(k, 0)) - n)
	if int(bag[k]) == 0:
		bag.erase(k)
	var meat_units := (2 if perfect else 1) * n
	var v := zone_value(shuck_zone) * float(meat_units)
	meat_count += meat_units
	meat_value += v
	stats["shucked"] = int(stats.get("shucked", 0)) + n
	# pearl rolls: one per oyster, but at most 8 per stack so huge streaks don't flood the pet shop
	var chance := pearl_chance() * (2.0 if perfect else 1.0)
	var found := 0
	for i in mini(n, 8):
		if rng.randf() < chance:
			found += 1 + (shuck_zone / 2)
	if found > 0:
		pearls += found
		stats["pearls"] = int(stats.get("pearls", 0)) + found
		out.pearl = true
		out["pearls_found"] = found
	out.opened = true
	out.count = n
	out.value = v * hand_mult()
	shuck_zone = -1
	shuck_hp = 0.0
	return out

## How many oysters crack at once at the current PERFECT streak.
func streak_batch() -> int:
	return Catalog.streak_batch(perfect_streak)

func shuck_progress() -> float:
	if shuck_zone < 0:
		return 0.0
	return 1.0 - clampf(shuck_hp / shuck_hp_max(shuck_zone), 0.0, 1.0)

## Daily dock order: only hand-shucked meat counts; a PERFECT fills it twice as fast.
func order_tip() -> float:
	return floor(debt_due() * Catalog.ORDER_SHARE)

## Oyster bar buys the player's catch only, not crew crates or kitchen tips.
func hand_mult() -> float:
	return cash_mult() * (1.35 if charter == "oyster" else 1.0)

## Sell pad: carried meat + everything in every beach's Meat Crate.
func sell() -> float:
	var hand := meat_value * hand_mult()
	var automated := _sum(crate_values) * cash_mult()
	var earned := hand + automated
	if earned <= 0.0:
		return 0.0
	day_hand += hand
	if phase == "work" and hand_delivered < Catalog.ORDER_SIZE:
		hand_delivered = mini(Catalog.ORDER_SIZE, hand_delivered + meat_count)
		if hand_delivered == Catalog.ORDER_SIZE:
			earned += order_tip()
			day_hand += order_tip()
			stats["orders"] = int(stats.get("orders", 0)) + 1
	day_crew += automated
	stats["sold"] = int(stats.get("sold", 0)) + meat_count + int(crate_total())
	meat_value = 0.0
	meat_count = 0
	crates.fill(0.0)
	crate_values.fill(0.0)
	_earn(earned)
	return earned

## Dump your bucket into a beach's Dock Bin so the shuckers there work it. Fills up to the
## warehouse cap, best oysters first. Returns how many oysters went in.
func deposit_bin(zone_i := 0) -> int:
	zone_i = clampi(zone_i, 0, Catalog.ZONES.size() - 1)
	var room := int(floor(storage_capacity() - float(bins[zone_i])))
	var moved := 0
	while room > 0:
		var z := _top_zone_in_bag()
		if z < 0:
			break
		var k := str(z)
		var n := mini(room, int(bag[k]))
		bag[k] = int(bag[k]) - n
		if int(bag[k]) <= 0:
			bag.erase(k)
		bins[zone_i] = float(bins[zone_i]) + float(n)
		bin_values[zone_i] = float(bin_values[zone_i]) + float(n) * zone_value(z)
		room -= n
		moved += n
	if shuck_zone >= 0 and not bag.has(str(shuck_zone)):
		shuck_zone = -1
		shuck_hp = 0.0
	if moved > 0:
		stats["deposited"] = int(stats.get("deposited", 0)) + moved
	return moved

func _earn(v: float) -> void:
	cash += v
	lifetime += v
	total_earned += v

# ================================================================ spending
func upgrade_cost(id: String) -> float:
	return Catalog.upgrade_cost(id, level(id))

func upgrade_maxed(id: String) -> bool:
	return level(id) >= int(Catalog.upgrade(id).get("max", 0))

## The first launch seals the loadout. No extra flag that could drift on save/resume.
func shop_open() -> bool:
	return phase == "prep"

func at_boathouse() -> bool:
	return shop_open() and day == 1

func between_days() -> bool:
	return shop_open() and day > 1

func choose_charter(id: String) -> bool:
	if not at_boathouse() or Catalog.charter(id).is_empty():
		return false
	charter = id
	return true

func buy_upgrade(id: String) -> bool:
	if not at_boathouse():
		return false
	if Catalog.upgrade(id).is_empty() or upgrade_maxed(id):
		return false
	var c := int(upgrade_cost(id))
	if scrip < c:
		return false
	scrip -= c
	upgrades[id] = level(id) + 1
	return true

func train_cost(id: String) -> float:
	return Catalog.train_cost(id, train_level(id))

func train_maxed(id: String) -> bool:
	return train_level(id) >= Catalog.TRAIN_MAX

## Courses apply to future hires; nobody is on the payroll at the Boathouse.
func can_train(id: String) -> bool:
	if not at_boathouse() or train_maxed(id):
		return false
	var c := Catalog.crew(id)
	if c.is_empty() or (c.robot and not lab):
		return false
	return scrip >= train_cost(id)

func train(id: String) -> bool:
	if not can_train(id):
		return false
	scrip -= int(train_cost(id))
	training[id] = train_level(id) + 1
	return true

func hire_cost(id: String, offset := 0) -> float:
	var price := Catalog.crew_cost(id, owned(id) + offset)
	return floor(price * 0.8) if charter == "union" else price

func batch_hire_cost(id: String, count: int) -> float:
	var cost := 0.0
	for i in count:
		cost += hire_cost(id, i)
	return cost

func can_hire(id: String) -> bool:
	if not between_days():
		return false
	var c := Catalog.crew(id)
	if c.is_empty():
		return false
	if bool(c.robot) and not lab:
		return false
	if free_slots(id) <= 0:
		return false
	return cash >= hire_cost(id)

func hire(id: String) -> bool:
	if not can_hire(id):
		return false
	cash -= hire_cost(id)
	crew[id] = owned(id) + 1
	# with a manual placement the new hire takes the best beach that has room
	if alloc.has(id):
		var per := _placed(id)
		for z in range(zones_unlocked - 1, -1, -1):
			if int(per[z]) < slots(z, id):
				per[z] = int(per[z]) + 1
				break
		alloc[id] = per
	return true

func buy_lab() -> bool:
	if not at_boathouse() or lab or scrip < Catalog.ROBOTICS_LAB_COST:
		return false
	scrip -= Catalog.ROBOTICS_LAB_COST
	lab = true
	return true

func factory_cost() -> float:
	return Catalog.factory_cost(factory)

func factory_maxed() -> bool:
	return factory >= Catalog.FACTORY_MAX

func buy_factory() -> bool:
	if not at_boathouse() or not lab or factory_maxed() or scrip < factory_cost():
		return false
	scrip -= int(factory_cost())
	factory += 1
	return true

func unlock_zone(i: int) -> bool:
	if not between_days() or i != zones_unlocked or i >= Catalog.ZONES.size():
		return false
	var c := zone_cost(i)
	if cash < c:
		return false
	cash -= c
	zones_unlocked += 1
	return true

## The merchant now sells permanent shells instead of resetting a live run.
func reshell() -> bool:
	if not can_reshell():
		return false
	scrip -= int(reshell_cost())
	shells += 1
	stats["reshells"] = int(stats.get("reshells", 0)) + 1
	return true

## Keep the wallet, equipment, training, robotics, shells, pets and records on this save.
func _reset_run() -> void:
	runs += 1
	cash = 0.0
	lifetime = 0.0
	run_scrip = 0
	charter = "oyster"
	zones_unlocked = 1
	crew = {}
	bag = {}
	meat_count = 0
	meat_value = 0.0
	shuck_hp = 0.0
	shuck_zone = -1
	_reset_outposts()
	day = 1
	phase = "prep"
	day_left = Catalog.DAY_SECONDS
	loan_left = Catalog.LOAN_TOTAL
	hand_delivered = 0
	day_hand = 0.0
	day_crew = 0.0
	day_stolen = 0.0
	day_gamble = 0.0
	table_forfeit = 0.0
	haul_floor = 0.0
	final_report = {}
	rally_left = 0.0
	event_timer = Catalog.EVENT_INTERVAL * 0.6
	hazards = []
	alloc = {}
	perfect_streak = 0
	event_id = ""
	event_left = 0.0

## After the shark came (or you won): start over on day 1.
func new_run() -> bool:
	if phase != "over" and phase != "won":
		return false
	_reset_run()
	return true

## Leave between days without collecting an extra night or recording a win.
func retire_run() -> bool:
	if not between_days():
		return false
	_reset_run()
	return true

# ================================================================ the day
## Tonight's payment: the day's installment (bigger on a wedding day), never more than the loan left.
func debt_due() -> float:
	var d := maxf(Catalog.debt(day), haul_floor)
	if has_hazard("wedding"):
		d = floor(d * Catalog.WEDDING_MULT)
	return minf(d, loan_left)

## How much more cash you need in the bank before nightfall.
func debt_short() -> float:
	return maxf(0.0, debt_due() - cash)

## Dawn → work: the clock starts, the shops shut.
func start_day() -> bool:
	if phase != "prep":
		return false
	phase = "work"
	day_left = Catalog.DAY_SECONDS
	hand_delivered = 0
	day_hand = 0.0
	day_crew = 0.0
	day_stolen = 0.0
	day_gamble = 0.0
	return true

# ================================================================ Old Gus's table
## Today's haul: everything you and the crew brought in today. You can bet up to all of it at once
## (and never more than you actually have). Only while the day runs.
func gamble_haul() -> float:
	return day_hand + day_crew

func gamble_max() -> float:
	if phase != "work":
		return 0.0
	return floor(maxf(0.0, minf(cash, gamble_haul() + minf(day_gamble, 0.0))))

## A round at the table settled: + you won, - you lost.
func gamble_settle(delta: float) -> void:
	table_forfeit = 0.0
	cash = maxf(0.0, cash + delta)
	day_gamble += delta
	stats["gambles"] = int(stats.get("gambles", 0)) + 1
	if delta > 0.0:
		stats["gamble_wins"] = int(stats.get("gamble_wins", 0)) + 1

## Call it a day early (only once tonight's payment is covered): the crew work out the rest of the
## clock on their own (your hands are done), then it's nightfall. Returns the seconds skipped.
func can_skip_day() -> bool:
	return phase == "work" and debt_short() <= 0.0

func fast_forward() -> float:
	if not can_skip_day():
		return 0.0
	var skipped := day_left
	var guard := 0
	while day_left > 0.0 and guard < 10000:
		guard += 1
		tick(minf(1.0, day_left))
	day_left = 0.0
	return skipped

## Dawn only: pay extra off the loan. Clearing it wins the game.
func pay_loan(amount: float) -> float:
	if not between_days():
		return 0.0
	var p := minf(minf(amount, cash), loan_left)
	if p <= 0.0:
		return 0.0
	cash -= p
	loan_left -= p
	if loan_left <= 0.5:
		loan_left = 0.0
		_win()
		final_report = {"day": day, "won": true, "payoff": true, "bank_before": cash + p, "due": p, "bank_after": cash, "loan_left": 0.0}
		_bank_scrip(final_report)
	return p

func _win() -> void:
	phase = "won"
	wins += 1
	best_day = maxi(best_day, day)

## Settle once, as part of the same transition as the shark's payment. Never pay
## on viewing a report or restarting. A dawn payoff already received last night's share.
func _bank_scrip(rep: Dictionary) -> void:
	var detail := {}
	if not rep.get("payoff", false):
		if day_hand + day_crew > 0.0:
			detail["Sales"] = Catalog.SALE_SCRIP
		if hand_delivered >= Catalog.ORDER_SIZE:
			detail["Kitchen"] = Catalog.ORDER_SCRIP
		if rep.paid:
			detail["Paid"] = Catalog.PAID_SCRIP
			if best_zone() > 0:
				detail["Coast"] = Catalog.BEACH_SCRIP * best_zone()
	if rep.won:
		detail["Loan cleared"] = Catalog.WIN_SCRIP
	var gain := 0
	for points in detail.values():
		gain += int(points)
	scrip += gain
	run_scrip += gain
	rep.merge({"scrip_detail": detail, "scrip_gain": gain, "run_scrip": run_scrip, "scrip": scrip})

## Nightfall: the shark collects. Returns the day's report for the summary screen:
## {day, hand, crew, stolen, earned, bank_before, due, paid, bank_after, loan_left, next_due, over, won, hazards}
func end_day() -> Dictionary:
	if phase != "work":
		return {}
	var due := debt_due()
	var rep := {"day": day, "hand": day_hand, "crew": day_crew, "stolen": day_stolen * cash_mult(), "gamble": day_gamble, "earned": day_hand + day_crew,
		"bank_before": cash, "due": due, "paid": cash >= due, "over": false, "won": false, "hazards": hazards.duplicate(true)}
	if cash >= due:
		cash -= due
		loan_left = maxf(0.0, loan_left - due)
		best_day = maxi(best_day, day)
		if loan_left <= 0.5:
			loan_left = 0.0
			_win()
			rep.won = true
		else:
			haul_floor = maxf(haul_floor, floor((day_hand + day_crew) * Catalog.SHARK_SHARE))
			day += 1
			phase = "prep"
			roll_hazards()
	else:
		phase = "over"
		best_day = maxi(best_day, day - 1)
		rep.over = true
	day_left = Catalog.DAY_SECONDS
	perfect_streak = 0
	rally_left = 0.0
	rep.bank_after = cash
	rep.loan_left = loan_left
	rep.next_due = debt_due()
	_bank_scrip(rep)
	if phase in ["over", "won"]:
		final_report = rep.duplicate(true)
	return rep

# ================================================================ pets
func hatch(clam_id: String) -> String:
	var c := Catalog.clam(clam_id)
	if c.is_empty() or not at_boathouse() or pearls < int(c.cost):
		return ""
	pearls -= int(c.cost)
	var weights: Array = c.weights
	var total := 0.0
	for w in weights:
		total += float(w)
	var roll := rng.randf() * total
	var pick := 0
	for i in weights.size():
		roll -= float(weights[i])
		if roll <= 0.0 and float(weights[i]) > 0.0:
			pick = i
			break
	var id := str(Catalog.PETS[pick].id)
	pets.append(id)
	stats["clams"] = int(stats.get("clams", 0)) + 1
	if equipped.size() < Catalog.PET_SLOTS:
		equipped.append(pets.size() - 1)
	return id

func toggle_equip(i: int) -> bool:
	if not at_boathouse() or i < 0 or i >= pets.size():
		return false
	if equipped.has(i):
		equipped.erase(i)
		return true
	if equipped.size() >= Catalog.PET_SLOTS:
		return false
	equipped.append(i)
	return true

func equip_best() -> void:
	if not at_boathouse():
		return
	var idx: Array = []
	for i in pets.size():
		idx.append(i)
	idx.sort_custom(func(a: int, b: int) -> bool:
		return float(Catalog.pet(str(pets[a])).mult) > float(Catalog.pet(str(pets[b])).mult))
	equipped = idx.slice(0, Catalog.PET_SLOTS)

## Fuse three of the same pet into the next-rarity pet up (if one exists). Returns new id or "".
func fuse(id: String) -> String:
	if not at_boathouse():
		return ""
	var found: Array = []
	for i in pets.size():
		if str(pets[i]) == id:
			found.append(i)
	if found.size() < 3:
		return ""
	var p := Catalog.pet(id)
	var target := ""
	for q in Catalog.PETS:
		if int(q.rarity) == int(p.rarity) + 1:
			target = str(q.id)
			break
	if target == "":
		return ""
	found = found.slice(0, 3)
	found.sort()
	found.reverse()
	for i in found:
		pets.remove_at(int(i))
	equipped = []
	pets.append(target)
	equip_best()
	return target

# ================================================================ time
## Advance the crew pipeline, the event clock and (while working) the day clock.
## Returns {sold, event_started, event_ended, day_over}.
func tick(dt: float, run_events := true) -> Dictionary:
	var out := {"sold": 0.0, "event_started": "", "event_ended": "", "day_over": false}
	if phase == "work":
		day_left -= dt
		if day_left <= 0.0:
			day_left = 0.0
			out.day_over = true
	var gulls := phase == "work" and has_hazard("gulls")
	var cap := storage_capacity()
	var asg := assignment()
	var crew_shucked := 0.0
	for z in zones_unlocked:
		var value := zone_value(z)
		# catch
		var c := role_rate("catch", z, asg) * dt
		if c > 0.0:
			var added := minf(c, maxf(0.0, cap - float(bins[z])))
			bins[z] = float(bins[z]) + added
			bin_values[z] = float(bin_values[z]) + added * value
		# shuck
		var s := minf(role_rate("shuck", z, asg) * dt, float(bins[z]))
		s = minf(s, maxf(0.0, cap - float(crates[z])))
		if s > 0.0:
			var moved_value := float(bin_values[z]) * (s / float(bins[z]))
			bins[z] = float(bins[z]) - s
			bin_values[z] = float(bin_values[z]) - moved_value
			if float(bins[z]) < 1e-6:
				bins[z] = 0.0
				bin_values[z] = 0.0
			crates[z] = float(crates[z]) + s
			crate_values[z] = float(crate_values[z]) + moved_value
			crew_shucked += s
		# sell
		var sl := minf(role_rate("sell", z, asg) * dt, float(crates[z]))
		if sl > 0.0 and float(crates[z]) > 0.0:
			var base := float(crate_values[z]) * (sl / float(crates[z]))
			crates[z] = float(crates[z]) - sl
			crate_values[z] = float(crate_values[z]) - base
			var earned := base * cash_mult()
			_earn(earned)
			day_crew += earned
			out.sold = float(out.sold) + earned
		# Gull Heist: the gulls take a bite out of every crate
		if gulls and float(crates[z]) > 0.0:
			var k := clampf(Catalog.GULL_RATE * dt, 0.0, 1.0)
			day_stolen += float(crate_values[z]) * k
			crates[z] = float(crates[z]) * (1.0 - k)
			crate_values[z] = float(crate_values[z]) * (1.0 - k)
	# Limit automated pearls to one every six seconds across the entire coast.
	pearl_frac += minf(crew_shucked * 0.002, dt / 6.0) * (5.0 if event_id == "pearl_storm" else 1.0)
	var whole := floori(pearl_frac)
	if whole > 0:
		pearls += whole
		pearl_frac -= whole
		stats["pearls"] = int(stats.get("pearls", 0)) + whole
	rally_left = maxf(0.0, rally_left - dt)
	# events
	if run_events:
		if event_left > 0.0:
			event_left -= dt
			if event_left <= 0.0:
				out.event_ended = event_id
				event_id = ""
				event_left = 0.0
		else:
			event_timer -= dt
			if event_timer <= 0.0:
				var e: Dictionary = Catalog.EVENTS[rng.randi() % Catalog.EVENTS.size()]
				start_event("frenzy" if e.id == "crew_coffee" and crew.is_empty() else str(e.id))
				out.event_started = event_id
	return out

func start_event(id: String) -> void:
	for e in Catalog.EVENTS:
		if e.id == id:
			event_id = id
			event_left = float(e.seconds)
			event_timer = Catalog.EVENT_INTERVAL * rng.randf_range(0.8, 1.3)
			return

# ================================================================ guidance
## The "next goal" line on the HUD: always one concrete thing to do.
func next_goal() -> String:
	if at_boathouse():
		return "Spend scrip at the stalls before launch. Your upgrades stay with this save."
	if phase == "prep":
		return "Hire crew or open gates before day %d. Tonight he wants %s." % [day, Num.cash(debt_due())]
	if phase == "work" and debt_short() > 0.0 and int(stats.get("sold", 0)) > 0:
		return "Make %s more before nightfall or the shark breaks your knees" % Num.cash(debt_short())
	if phase == "work" and int(stats.get("sold", 0)) > 0 and debt_short() <= 0.0 and day_left > 20.0:
		if zones_unlocked < Catalog.ZONES.size():
			var gate := zone_cost(zones_unlocked)
			var beach := str(Catalog.zone(zones_unlocked).name)
			return "Open the gate to %s at dawn." % beach if cash >= debt_due() + gate else "Save %s more for %s after tonight’s cut." % [Num.cash(debt_due() + gate - cash), beach]
		return "Bank %s to clear the loan at dawn." % Num.cash(loan_left)
	if int(stats.get("caught", 0)) == 0:
		return "Click the oysters on the beach to rake them up!"
	if int(stats.get("shucked", 0)) == 0:
		return "Walk to the SHUCK BENCH and stab oysters open (click!)"
	if int(stats.get("sold", 0)) == 0:
		return "Step on the green SELL PAD to sell your meat"
	if zones_unlocked < 2:
		return "Save %s to open the gate to Rocky Point" % Num.cash(zone_cost(1))
	if owned("deckhand") == 0:
		return "At dawn, hire your first Deckhand at the Hiring Hall"
	if owned("shucker") == 0:
		return "Hire a Shucker so the Dock Bin gets shucked"
	if int(stats.get("deposited", 0)) == 0 and bin_total() < 1.0:
		return "Click the DOCK BIN at HQ to dump your bucket in for your Shuckers"
	if owned("coordinator") == 0:
		return "Hire a Coordinator to sell crate meat for you"
	if free_slots("deckhand") == 0 and free_slots("shucker") == 0 and zones_unlocked < Catalog.ZONES.size() and cash < zone_cost(zones_unlocked):
		return "Open %s (%s) for more crew slots" % [Catalog.zone(zones_unlocked).name, Num.cash(zone_cost(zones_unlocked))]
	if not lab:
		return "Save %d scrip for the Robotics Lab before your next run." % Catalog.ROBOTICS_LAB_COST
	if owned("rakebot") == 0:
		return "Build your first RakeBot"
	if zones_unlocked < Catalog.ZONES.size():
		return "Next gate: %s for %s" % [Catalog.zone(zones_unlocked).name, Num.cash(zone_cost(zones_unlocked))]
	return "You own the whole coast. Become Poseidon's Accountant."

# ================================================================ save
func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION, "rng_state": str(rng.state), "final_report": final_report,
		"scrip": scrip, "run_scrip": run_scrip, "charter": charter,
		"event_id": event_id, "event_left": event_left, "event_timer": event_timer,
		"shuck_zone": shuck_zone, "shuck_hp": shuck_hp, "perfect_streak": perfect_streak,
		"day_stolen": day_stolen, "hand_delivered": hand_delivered, "haul_floor": haul_floor, "rally_left": rally_left, "table_forfeit": table_forfeit,
		"cash": cash, "lifetime": lifetime, "total_earned": total_earned,
		"pearls": pearls, "pearl_frac": pearl_frac, "shells": shells,
		"upgrades": upgrades.duplicate(), "zones_unlocked": zones_unlocked,
		"crew": crew.duplicate(), "training": training.duplicate(), "lab": lab, "factory": factory,
		"bag": bag.duplicate(), "meat_count": meat_count, "meat_value": meat_value,
		"bins": bins.duplicate(), "bin_values": bin_values.duplicate(), "crates": crates.duplicate(), "crate_values": crate_values.duplicate(),
		"pets": pets.duplicate(), "equipped": equipped.duplicate(),
		"stats": stats.duplicate(), "last_seen": last_seen,
		"day": day, "phase": phase, "day_left": day_left, "loan_left": loan_left, "day_hand": day_hand, "day_crew": day_crew, "day_gamble": day_gamble,
		"best_day": best_day, "runs": runs, "wins": wins, "hazards": hazards.duplicate(true), "alloc": alloc.duplicate(true),
	}

static func from_dict(d: Dictionary) -> Empire:
	var e := Empire.new()
	# v2 = before the loan shark: it loads on day 1 at dawn with the full loan
	if int(d.get("version", 0)) < 2 or int(d.get("version", 0)) > SAVE_VERSION:
		return e
	e.cash = float(d.get("cash", 0.0))
	# v2/v3 keep their owned equipment as permanent unlocks. No replay of old nights.
	e.scrip = maxi(0, int(d.get("scrip", 0)))
	e.run_scrip = maxi(0, int(d.get("run_scrip", 0)))
	var selected := str(d.get("charter", "oyster"))
	if not Catalog.charter(selected).is_empty():
		e.charter = selected
	e.lifetime = float(d.get("lifetime", 0.0))
	e.total_earned = float(d.get("total_earned", 0.0))
	e.pearls = int(d.get("pearls", 0))
	e.pearl_frac = float(d.get("pearl_frac", 0.0))
	e.shells = int(d.get("shells", 0))
	e.upgrades = _int_dict(d.get("upgrades", {}))
	e.zones_unlocked = clampi(int(d.get("zones_unlocked", 1)), 1, Catalog.ZONES.size())
	e.crew = _int_dict(d.get("crew", {}))
	e.training = _int_dict(d.get("training", {}))
	e.lab = bool(d.get("lab", false))
	e.factory = int(d.get("factory", 0))
	e.bag = _int_dict(d.get("bag", {}))
	e.meat_count = int(d.get("meat_count", 0))
	e.meat_value = float(d.get("meat_value", 0.0))
	_load_arr(e.bins, d.get("bins", []))
	_load_arr(e.bin_values, d.get("bin_values", []))
	_load_arr(e.crates, d.get("crates", []))
	_load_arr(e.crate_values, d.get("crate_values", []))
	# older saves had one shared bin + crate
	if d.has("dock_bin"):
		e.bins[0] = float(d.get("dock_bin", 0.0))
		e.bin_values[0] = float(d.get("bin_value", e.bins[0] * float(Catalog.zone(0).value)))
		e.crates[0] = float(d.get("crate", 0.0))
		e.crate_values[0] = float(d.get("crate_value", 0.0))
	e.pets = Array(d.get("pets", [])).map(func(x: Variant) -> String: return str(x))
	e.equipped = Array(d.get("equipped", [])).map(func(x: Variant) -> int: return int(x))
	var st: Dictionary = d.get("stats", {})
	for k in st.keys():
		e.stats[k] = int(st[k])
	e.last_seen = float(d.get("last_seen", 0.0))
	e.day = maxi(1, int(d.get("day", 1)))
	e.phase = str(d.get("phase", "prep"))
	if not e.phase in ["prep", "work", "over", "won"]:
		e.phase = "prep"
	e.day_left = clampf(float(d.get("day_left", Catalog.DAY_SECONDS)), 0.0, Catalog.DAY_SECONDS)
	e.loan_left = float(d.get("loan_left", Catalog.LOAN_TOTAL))
	e.day_hand = float(d.get("day_hand", 0.0))
	e.day_crew = float(d.get("day_crew", 0.0))
	e.day_gamble = float(d.get("day_gamble", 0.0))
	if d.has("rng_state"):
		e.rng.state = int(str(d.rng_state))
	e.event_id = str(d.get("event_id", ""))
	e.event_left = float(d.get("event_left", 0.0))
	e.event_timer = float(d.get("event_timer", e.event_timer))
	e.shuck_zone = int(d.get("shuck_zone", -1))
	e.shuck_hp = float(d.get("shuck_hp", 0.0))
	e.perfect_streak = int(d.get("perfect_streak", 0))
	e.rally_left = float(d.get("rally_left", 0.0))
	e.haul_floor = float(d.get("haul_floor", 0.0))
	e.hand_delivered = int(d.get("hand_delivered", 0))
	e.day_stolen = float(d.get("day_stolen", 0.0))
	e.final_report = d.get("final_report", {})
	if e.phase == "work" and float(d.get("table_forfeit", 0.0)) < 0.0:
		e.gamble_settle(float(d.table_forfeit))
	e.best_day = int(d.get("best_day", 0))
	e.runs = maxi(1, int(d.get("runs", 1)))
	e.wins = int(d.get("wins", 0))
	for h in Array(d.get("hazards", [])):
		if typeof(h) == TYPE_DICTIONARY:
			e.hazards.append({"id": str(h.get("id", "")), "zone": int(h.get("zone", -1)), "crew": str(h.get("crew", "")), "paid": bool(h.get("paid", false))})
	var al: Variant = d.get("alloc", {})
	if typeof(al) == TYPE_DICTIONARY:
		for k in al.keys():
			var per := _zeros()
			_load_arr(per, al[k])
			e.alloc[str(k)] = per.map(func(x: Variant) -> int: return int(x))
	return e

static func _load_arr(into: Array, v: Variant) -> void:
	if typeof(v) != TYPE_ARRAY:
		return
	for i in mini(into.size(), (v as Array).size()):
		into[i] = float(v[i])

static func _int_dict(v: Variant) -> Dictionary:
	var out := {}
	if typeof(v) == TYPE_DICTIONARY:
		for k in v.keys():
			out[str(k)] = int(v[k])
	return out
