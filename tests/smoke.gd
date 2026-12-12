extends SceneTree
## SHUCK Simulator headless smoke test: economy rules + a simulated player for pacing.
## Run: Godot --headless --path . --script tests/smoke.gd

var failures: Array[String] = []
var checks := 0

func check(cond: bool, msg: String) -> void:
	checks += 1
	if cond:
		print("  ok   ", msg)
	else:
		failures.append(msg)
		print("  FAIL ", msg)

func _initialize() -> void:
	print("SHUCK Simulator smoke test")
	test_numbers()
	test_catch_shuck_sell()
	test_streak()
	test_upgrades_and_zones()
	test_crew_pipeline()
	test_pets()
	test_reshell()
	test_save()
	test_save_slots()
	test_day_cycle()
	test_boathouse()
	test_allocation()
	test_hazards()
	test_gamble()
	test_blackjack()
	test_workday()
	test_pacing()
	print("")
	if failures.is_empty():
		print("PASS — %d checks" % checks)
		quit(0)
	else:
		print("FAIL — %d/%d checks failed" % [failures.size(), checks])
		for f in failures:
			print("   * ", f)
		quit(1)

func test_numbers() -> void:
	print("numbers")
	check(Num.short(999.0) == "999", "999 stays 999")
	check(Num.short(1500.0) == "1.50K", "1500 → 1.50K (%s)" % Num.short(1500.0))
	check(Num.short(2.5e9) == "2.50B", "2.5e9 → 2.50B")
	check(Num.cash(12345678.0) == "$12.3M", "cash 12.3M (%s)" % Num.cash(12345678.0))
	check(Catalog.ZONES.size() == 8, "eight zones")
	var prev := -1.0
	var ok := true
	for z in Catalog.ZONES:
		ok = ok and float(z.gate) > prev and float(z.value) > 0.0
		prev = float(z.gate)
	check(ok, "zone gates strictly increase")

func test_catch_shuck_sell() -> void:
	print("catch → shuck → sell")
	var e := Empire.new(42)
	e.choose_charter("union")
	check(e.rank_name() == "Lowly Fisherman", "you start as a Lowly Fisherman")
	var cap := e.bag_capacity()
	for i in cap:
		e.catch_oyster(0)
	check(e.bag_full(), "bucket fills at %d" % cap)
	check(not e.catch_oyster(0), "a full bucket refuses more")
	var opened := 0
	var guard := 0
	while e.has_oysters() and guard < 1000:
		var r := e.shuck_hit(false)
		if r.opened:
			opened += 1
		guard += 1
	check(opened == cap, "every oyster shucks open (%d)" % opened)
	check(e.meat_count == cap, "one meat per normal shuck")
	var earned := e.sell()
	check(is_equal_approx(earned, float(cap) * 2.0), "Dock Blue meat sells for $2 each (%s)" % earned)
	check(e.meat_count == 0 and e.cash == earned, "selling empties meat into cash")
	# perfect shucks give double meat
	var e2 := Empire.new(1)
	e2.catch_oyster(0)
	var r2 := {}
	for i in 10:
		r2 = e2.shuck_hit(true)
		if r2.opened:
			break
	check(r2.opened and e2.meat_count == 2, "PERFECT shuck yields x2 meat")
	check(not e2.shuck_hit(false).ok, "no oysters → no shuck")

## PERFECT streaks crack several oysters at once (never more than you carry); a miss resets it.
func test_streak() -> void:
	print("perfect streak")
	check(Catalog.streak_batch(4) == 1 and Catalog.streak_batch(5) == 2 and Catalog.streak_batch(10) == 4 and Catalog.streak_batch(50) == 8, "tiers: x5 → 2, x10 → 4, x50 → 8")
	check(Catalog.streak_batch(100) == 16 and Catalog.streak_batch(200) == 32 and Catalog.streak_batch(500) == 64 and Catalog.streak_batch(1000) == 128, "tiers: x100 → 16 … x1000 → 128")
	var e := Empire.new(61)
	e.upgrades = {"knife": 60, "bucket": 40}
	for i in 12:
		e.catch_oyster(0)
	var opened := 0
	var r := {}
	for i in 4:
		r = e.shuck_hit(true)
		opened += int(r.count)
	check(e.perfect_streak == 4 and opened == 4, "below x5: one oyster per crack (%d)" % opened)
	r = e.shuck_hit(true)
	check(bool(r.tier_up) and int(r.count) == 2 and e.bag_count() == 6, "5th PERFECT in a row cracks 2 at once (bag %d)" % e.bag_count())
	check(e.meat_count == 4 * 2 + 2 * 2, "each oyster in the stack gives PERFECT meat (%d)" % e.meat_count)
	e.perfect_streak = 10
	r = e.shuck_hit(true)
	check(int(r.count) == 4 and e.bag_count() == 2, "x10 cracks 4")
	e.perfect_streak = 999
	r = e.shuck_hit(true)
	check(int(r.count) == 2 and e.bag_count() == 0 and not e.has_oysters(), "a huge streak never takes more oysters than you carry (%d)" % int(r.count))
	check(not e.shuck_hit(true).ok, "an empty bucket shucks nothing")
	e.catch_oyster(0)
	e.shuck_hit(false)
	check(e.perfect_streak == 0, "a miss resets the streak")

func test_upgrades_and_zones() -> void:
	print("upgrades and zones")
	# tool balance: tools should be a grind that keeps pace with the beaches, not outrun them
	var spent := 0.0
	var lv := 0
	while Catalog.rake_damage(lv) < float(Catalog.zone(2).hp):
		spent += Catalog.upgrade_cost("rake", lv)
		lv += 1
	check(spent > 200.0, "one-clicking Kelp Forest takes over 25 Shallows paydays (%d scrip, Lv %d)" % [spent, lv])
	check(Catalog.bucket_capacity(30) < 250, "the bucket grows steadily, not exponentially (Lv 30 holds %d)" % Catalog.bucket_capacity(30))
	check(Catalog.rake_damage(40) < float(Catalog.zone(7).hp), "even Rake Lv 40 can't one-shot Golden Atoll oysters (%s)" % Num.short(Catalog.rake_damage(40)))
	var e := Empire.new(3)
	check(not e.buy_upgrade("rake"), "can't buy broke")
	e.cash = 1000.0
	check(not e.buy_upgrade("rake"), "run cash cannot pay for equipment")
	e.scrip = 100
	var c := e.upgrade_cost("rake")
	check(e.buy_upgrade("rake") and e.level("rake") == 1 and e.scrip == 100 - c and e.cash == 1000.0, "rake Lv1 costs %s scrip" % c)
	check(e.upgrade_cost("rake") > c, "next level costs more")
	check(e.rake_damage() > 1.0, "rake hits harder")
	var b0 := Catalog.bucket_capacity(0)
	e.buy_upgrade("bucket")
	check(e.bag_capacity() > b0, "bucket grows %d → %d" % [b0, e.bag_capacity()])
	check(not e.unlock_zone(1) and not e.hire("deckhand"), "no run purchases before launch")
	e.day = 2
	check(not e.unlock_zone(2), "zones open in order")
	check(e.unlock_zone(1) and e.zones_unlocked == 2, "Rocky Point opens for %s" % Num.cash(Catalog.zone(1).gate))
	check(e.can_enter(1) and not e.can_enter(2), "gate state")

func test_crew_pipeline() -> void:
	print("crew pipeline")
	var e := Empire.new(5)
	e.day = 2
	e.cash = 1e6
	e.hire("deckhand")
	e.tick(10.0, false)
	check(is_equal_approx(e.bin_total(), Catalog.crew("deckhand").rate * 10.0), "1 deckhand fills the Dock Bin at its rate (%s)" % e.bin_total())
	e.hire("shucker")
	e.tick(10.0, false)
	check(e.crate_total() > 0.0, "shucker fills the Meat Crate (%s)" % e.crate_total())
	var before := e.cash
	var sold := e.sell()
	check(sold > 0.0 and e.crate_total() == 0.0, "the Sell Pad empties the crate too (%s)" % sold)
	e.hire("coordinator")
	before = e.cash
	e.tick(60.0, false)
	check(e.cash > before, "a coordinator sells automatically")
	check(is_equal_approx(e.crew_mult(), 1.0 + Catalog.COORDINATOR_BOOST), "a Coordinator boosts all crew +%d%%" % int(Catalog.COORDINATOR_BOOST * 100.0))
	check(e.free_slots("coordinator") == 0 and not e.hire("coordinator"), "one Coordinator per beach")
	check(is_equal_approx(Catalog.crew_cost("coordinator", 1), Catalog.crew_cost("coordinator", 0) * 3.5), "each Coordinator costs 3.5x the last")
	var ec := Empire.new(51)
	ec.crew = {"deckhand": 4, "shucker": 4, "coordinator": 1}
	ec.tick(120.0, false)
	check(ec.crate_total() < 1.0, "one Coordinator sells a full beach's meat as fast as it's shucked (%s left)" % ec.crate_total())
	e.cash = 1e10
	check(not e.hire("rakebot"), "robots need the lab")
	var bots := Empire.new(52)
	bots.scrip = 500
	var r := bots.unit_rate("rakebot")
	check(not bots.train("rakebot") and not bots.buy_factory(), "firmware and factories need the lab")
	check(bots.buy_lab() and bots.buy_factory() and bots.unit_rate("rakebot") == r * 2.0, "Mega-Factory doubles robots")
	bots.day = 2
	bots.cash = 1e10
	check(bots.hire("rakebot"), "lab unlocks RakeBots")
	# storage cap
	var e2 := Empire.new(6)
	e2.crew = {"deckhand": 100}
	e2.tick(1000.0, false)
	check(float(e2.bins[0]) <= e2.storage_capacity(), "Dock Bin respects warehouse cap")
	# training: a second path that speeds every unit up
	var e4 := Empire.new(8)
	e4.cash = 1e6
	check(not e4.train("deckhand"), "training needs scrip")
	e4.scrip = 50
	var r0 := e4.unit_rate("deckhand")
	check(e4.train("deckhand") and e4.train_level("deckhand") == 1, "train future deckhands")
	e4.day = 2
	e4.hire("deckhand")
	check(is_equal_approx(e4.catch_rate(), r0 * Catalog.train_mult(1)), "training +25%% speed (%s → %s)" % [r0, e4.catch_rate()])
	check(e4.train_cost("deckhand") > Catalog.train_cost("deckhand", 0), "training gets pricier")
	# you can feed the Dock Bin yourself
	var e5 := Empire.new(9)
	e5.zones_unlocked = 2
	for i in 5:
		e5.catch_oyster(1)
	check(e5.deposit_bin(1) == 5 and e5.bag_count() == 0 and is_equal_approx(float(e5.bins[1]), 5.0), "dump the bucket into the Dock Bin")
	e5.crew = {"shucker": 3}
	e5.tick(60.0, false)
	check(is_equal_approx(e5.crate_total(), 5.0) and is_equal_approx(Empire._sum(e5.crate_values), 5.0 * float(Catalog.zone(1).value)), "shuckers work your oysters at their zone value (%s)" % Empire._sum(e5.crate_values))
	check(e5.bin_total() == 0.0 and Empire._sum(e5.bin_values) == 0.0, "bin empties cleanly")
	var e6 := Empire.new(10)
	for i in 3:
		e6.catch_oyster(0)
	e6.bins[0] = e6.storage_capacity() - 1.0
	check(e6.deposit_bin() == 1 and e6.bag_count() == 2, "deposit respects the warehouse cap")
	var rt := Empire.from_dict(JSON.parse_string(JSON.stringify(e4.to_dict())))
	check(rt.train_level("deckhand") == 1, "training round-trips through the save")
	# beach slots: crew fill the Muddy Shallows first, then the next beach up; no slots = no hire
	var e7 := Empire.new(13)
	e7.day = 2
	e7.cash = 1e12
	e7.zones_unlocked = 3
	var first := Catalog.crew_slots(2, "deckhand")
	for i in first + 2:
		e7.hire("deckhand")
	var asg: Array = e7.assignment()["deckhand"]
	check(int(asg[2]) == first and int(asg[1]) == 2 and int(asg[0]) == 0, "unplaced crew fill the BEST beach first, then the next down (%s)" % str(asg.slice(0, 3)))
	var total := e7.total_slots("deckhand")
	while e7.owned("deckhand") < total:
		e7.hire("deckhand")
	check(e7.free_slots("deckhand") == 0 and not e7.hire("deckhand"), "can't hire with every beach slot full (%d)" % total)
	e7.zones_unlocked = 4
	check(int(e7.assignment()["deckhand"][3]) == Catalog.crew_slots(3, "deckhand") and e7.hire("deckhand"), "a new beach opens slots and the crew move up to it")
	var e8 := Empire.new(14)
	e8.zones_unlocked = 2
	e8.crew = {"deckhand": 4, "shucker": 4}
	e8.alloc = {"deckhand": _per([2, 2]), "shucker": _per([2, 2])}
	e8.tick(30.0, false)
	check(float(e8.crates[1]) > 0.0 and float(e8.crates[0]) > 0.0 and is_equal_approx(Empire._sum(e8.crate_values), float(e8.crates[0]) * float(Catalog.zone(0).value) + float(e8.crates[1]) * float(Catalog.zone(1).value)), "crew work and earn at their own beach's value")
	check(is_equal_approx(e8.unit_rate("shucker"), e8.unit_rate("deckhand")) and is_equal_approx(e8.unit_rate("shuckbot"), e8.unit_rate("rakebot")), "a Shucker keeps pace with a Deckhand (robots too)")
	var e9 := Empire.new(15)
	e9.crew = {"deckhand": 3, "shucker": 3}
	e9.upgrades = {"warehouse": 10}
	e9.tick(600.0, false)
	check(float(e9.bins[0]) < 1.0, "matched crews keep the Dock Bin from piling up (%s left)" % e9.bins[0])
	var old := e4.to_dict()
	old.erase("bins")
	old["dock_bin"] = 7.0
	check(is_equal_approx(float(Empire.from_dict(old).bins[0]), 7.0), "old single-bin saves migrate")

## A per-zone array from the first few values (the rest zero).
func _per(first: Array) -> Array:
	var a: Array = []
	a.resize(Catalog.ZONES.size())
	a.fill(0)
	for i in first.size():
		a[i] = int(first[i])
	return a

func test_pets() -> void:
	print("pets")
	var e := Empire.new(11)
	check(e.hatch("common") == "", "no pearls → no hatch")
	e.pearls = 500
	var got: Dictionary = {}
	for i in 60:
		var id := e.hatch("common")
		got[id] = true
	check(e.pets.size() == 60, "60 pets hatched")
	check(e.equipped.size() == Catalog.PET_SLOTS, "auto-equips up to %d" % Catalog.PET_SLOTS)
	check(got.size() >= 3, "variety from a clam (%d kinds)" % got.size())
	e.equip_best()
	check(e.pet_mult() > 1.2, "equipped pets multiply cash (x%s)" % e.pet_mult())
	var e2 := Empire.new(12)
	e2.pets = ["hermit", "hermit", "hermit"]
	var f := e2.fuse("hermit")
	check(f != "" and int(Catalog.pet(f).rarity) == 1 and e2.pets.size() == 1, "fuse 3 commons → uncommon (%s)" % f)
	# distribution of the mythic clam
	var e3 := Empire.new(13)
	e3.pearls = 300 * 2000
	var leg := 0
	for i in 2000:
		if int(Catalog.pet(e3.hatch("mythic")).rarity) >= 3:
			leg += 1
	check(leg > 1300, "Abyssal Clam is mostly epic+ (%d/2000)" % leg)

func test_reshell() -> void:
	print("Golden Shells")
	var e := Empire.new(21)
	e.cash = 5e5
	check(not e.reshell(), "not before the target")
	e._earn(1000.0)
	e.scrip = int(e.reshell_cost())
	e.upgrades = {"rake": 10}
	e.pets = ["seal"]
	e.equipped = [0]
	e.pearls = 9
	check(e.reshell(), "Golden Shell at %d scrip" % Catalog.reshell_cost(0))
	check(e.shells == 1 and e.scrip == 0 and e.level("rake") == 10 and e.runs == 1, "shell costs scrip without resetting progress")
	check(e.pets.size() == 1 and e.pearls == 9, "pets and pearls kept")
	check(is_equal_approx(e.shell_mult(), 1.5), "Golden Shell = +50% cash")
	check(e.reshell_cost() > Catalog.reshell_cost(0), "next re-shell costs more")
	check(e.rank() > 0, "rank survives (based on all-time earnings)")

func test_save() -> void:
	print("save")
	var e := Empire.new(31)
	e.cash = 12345.5
	e.upgrades = {"knife": 3}
	e.crew = {"shucker": 2}
	e.pets = ["otter", "seal"]
	e.equipped = [1]
	e.bag = {"1": 4}
	e.zones_unlocked = 3
	var d := e.to_dict()
	var parsed: Variant = JSON.parse_string(JSON.stringify(d))
	var r := Empire.from_dict(parsed)
	check(is_equal_approx(r.cash, 12345.5), "cash round-trips")
	check(r.level("knife") == 3 and r.owned("shucker") == 2, "upgrades + crew round-trip")
	check(r.pets == ["otter", "seal"] and r.equipped == [1], "pets round-trip")
	check(r.bag_count() == 4 and r.zones_unlocked == 3, "bucket + zones round-trip")
	var old := Empire.from_dict({"version": 1, "money": 999})
	check(old.cash == 0.0, "old shift-based saves start a fresh empire")

## Save slots in a scratch folder: list order, latest, next free slot, delete, legacy migration.
func test_save_slots() -> void:
	print("save slots")
	var dir := "user://smoke_saves"
	var st := SaveStore.new(dir)
	for s in st.list():
		st.delete(int(s.slot))
	check(st.list().is_empty() and st.latest() == -1 and st.next_free() == 1, "empty save folder")
	var a := Empire.new(41)
	a.cash = 111.0
	a.scrip = 27
	a.buy_upgrade("knife")
	var b := Empire.new(42)
	b.cash = 222.0
	b.zones_unlocked = 3
	st.write(1, a, {"name": "Save 1", "last_played": 1000.0, "play_time": 60.0})
	st.write(2, b, {"name": "Save 2", "last_played": 2000.0, "play_time": 7200.0})
	var l := st.list()
	check(l.size() == 2 and int(l[0].slot) == 2 and st.latest() == 2, "most recently played first")
	check(str(l[0].zone) == "Kelp Forest" and is_equal_approx(float(l[0].cash), 222.0), "slot summary (zone, cash)")
	check(st.next_free() == 3, "new game takes the next free slot")
	var back := Empire.from_dict(st.read(1).empire)
	check(back.scrip == 24 and back.level("knife") == 1 and l[0].scrip == 0 and Empire.from_dict(st.read(2).empire).level("knife") == 0, "bank and purchases belong only to this save slot")
	check(is_equal_approx(back.cash, 111.0), "slot round-trips the empire")
	a.cash = 333.0
	check(st.write(1, a, {"last_played": 2000.0}), "a second save rotates the old slot")
	var broken := FileAccess.open(st.path(1), FileAccess.WRITE)
	broken.store_string("{")
	broken.close()
	check(float(st.read(1).empire.cash) == 111.0, "truncated save recovers the last valid slot")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(st.path(1)))
	check(st.list().size() == 2 and st.next_free() == 3, "backup alone keeps a slot visible and reserved")
	check(st.write(1, a, {}) and st.write(1, a, {}) and float(st.read(1).empire.cash) == 333.0, "saving resumes after recovery")
	st.delete(1)
	check(st.list().size() == 1 and st.next_free() == 1, "delete frees the slot")
	st.delete(2)
	var legacy := "user://smoke_legacy.json"
	var f := FileAccess.open(legacy, FileAccess.WRITE)
	f.store_string(JSON.stringify(b.to_dict()))
	f.close()
	check(st.migrate_legacy(legacy) == 1 and is_equal_approx(float(st.list()[0].cash), 222.0) and not FileAccess.file_exists(legacy), "the old single save moves into slot 1")
	st.delete(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy + ".bak"))

## The loan shark: dawn → work → nightfall. Shops only at dawn. Short at night = run over.
func test_day_cycle() -> void:
	print("day cycle")
	check(Catalog.debt(1) >= 75.0 and Catalog.debt(1) <= 150.0, "day 1 payment is a real bite (%s)" % Num.cash(Catalog.debt(1)))
	var ok := true
	for d in range(1, 120):
		ok = ok and Catalog.debt(d + 1) > Catalog.debt(d)
	check(ok, "every day's payment is bigger than the last")
	var paid := 0.0
	var d_win := 0
	for d in range(1, 400):
		paid += Catalog.debt(d)
		if paid >= Catalog.LOAN_TOTAL:
			d_win = d
			break
	check(d_win > 30 and d_win < 90, "nightly payments alone clear the %s loan on day %d" % [Num.cash(Catalog.LOAN_TOTAL), d_win])
	check(Catalog.LOAN_TOTAL > float(Catalog.zone(7).gate), "the loan is bigger than the last gate")
	var e := Empire.new(71)
	check(e.phase == "prep" and e.day == 1 and e.shop_open(), "a run starts at dawn on day 1")
	e.cash = 1e6
	check(e.start_day() and e.phase == "work" and not e.shop_open(), "START DAY shuts the shops")
	check(not e.buy_upgrade("rake") and not e.hire("deckhand") and not e.unlock_zone(1) and not e.buy_lab(), "no buying while the day runs")
	e.pearls = 100
	check(e.hatch("common") == "" and e.pearls == 100, "no clams while the day runs")
	var r := e.tick(Catalog.DAY_SECONDS * 0.5)
	check(not bool(r.day_over) and is_equal_approx(e.day_left, Catalog.DAY_SECONDS * 0.5), "the clock runs while working")
	r = e.tick(Catalog.DAY_SECONDS)
	check(bool(r.day_over) and e.day_left == 0.0, "the clock runs out")
	var due := e.debt_due()
	e.cash = due + 20.0
	var rep := e.end_day()
	check(bool(rep.paid) and is_equal_approx(e.cash, 20.0) and e.day == 2 and e.phase == "prep", "nightfall: the shark takes %s, on to dawn of day 2" % Num.cash(due))
	check(is_equal_approx(e.loan_left, Catalog.LOAN_TOTAL - due), "the payment comes off the loan")
	check(is_equal_approx(float(rep.bank_after), e.cash) and float(rep.next_due) > due, "the report has the bank and tomorrow's payment")
	e.tick(30.0)
	check(e.day_left == Catalog.DAY_SECONDS, "the clock doesn't run at dawn")
	# a day's earnings are split for the report
	var e2 := Empire.new(72)
	e2.start_day()
	e2.meat_value = 10.0
	e2.meat_count = 5
	e2.crates[0] = 3.0
	e2.crate_values[0] = 6.0
	e2.sell()
	check(is_equal_approx(e2.day_hand, 13.5) and is_equal_approx(e2.day_crew, 6.0), "Oyster bar boosts your meat but not the crew's")
	# broken knees
	e2.pets = ["seal"]
	e2.pearls = 7
	e2.shells = 1
	e2.upgrades = {"rake": 5}
	e2.cash = 1.0
	e2.day = 6
	rep = e2.end_day()
	check(bool(rep.over) and e2.phase == "over" and e2.best_day == 5, "short on cash: the run is over (best %d)" % e2.best_day)
	check(not e2.start_day() and not e2.buy_upgrade("rake"), "nothing to do but start over")
	check(e2.new_run() and e2.at_boathouse() and e2.level("rake") == 5 and e2.loan_left == Catalog.LOAN_TOTAL, "a new run: full loan, tools kept")
	check(e2.pets.size() == 1 and e2.pearls == 7 and e2.shells == 1 and e2.best_day == 5 and e2.runs == 2, "pets, pearls, shells and records survive")
	# winning: pay the loan off
	var e3 := Empire.new(73)
	e3.day = 2
	e3.cash = Catalog.LOAN_TOTAL + 5.0
	check(e3.pay_loan(1e9) == 1e9 and is_equal_approx(e3.loan_left, Catalog.LOAN_TOTAL - 1e9), "pay extra at dawn")
	e3.pay_loan(e3.cash)
	check(e3.phase == "won" and e3.loan_left == 0.0 and e3.wins == 1 and e3.scrip == Catalog.WIN_SCRIP, "dawn payoff pays the win bonus only")
	var e4 := Empire.new(74)
	e4.loan_left = 50.0
	e4.day = 30
	check(is_equal_approx(e4.debt_due(), 50.0), "the last payment is only what's left")
	e4.start_day()
	e4.cash = 60.0
	rep = e4.end_day()
	check(bool(rep.won) and e4.phase == "won" and e4.scrip == Catalog.PAID_SCRIP + Catalog.WIN_SCRIP, "last nightly payment earns both payment and win bonus")
	check(not e4.start_day() and e4.phase == "won", "a won run waits for a new one")
	# save round trip
	var e5 := Empire.new(75)
	e5.day = 12
	e5.start_day()
	e5.day_left = 77.0
	e5.loan_left = 123456.0
	e5.best_day = 20
	e5.hazards = [{"id": "strike", "zone": -1, "crew": "shucker", "paid": true}]
	e5.alloc = {"deckhand": _per([1, 2])}
	var b := Empire.from_dict(JSON.parse_string(JSON.stringify(e5.to_dict())))
	check(b.day == 12 and b.phase == "work" and is_equal_approx(b.day_left, 77.0) and is_equal_approx(b.loan_left, 123456.0) and b.best_day == 20, "the day and loan round-trip")
	check(b.hazards.size() == 1 and str(b.hazards[0].crew) == "shucker" and bool(b.hazards[0].paid) and int(b.alloc.deckhand[1]) == 2, "shenanigans and placements round-trip")
	var v2 := e5.to_dict()
	v2["version"] = 2
	for k in ["day", "phase", "loan_left", "hazards", "alloc"]:
		v2.erase(k)
	var old := Empire.from_dict(v2)
	check(old.day == 1 and old.phase == "prep" and old.loan_left == Catalog.LOAN_TOTAL, "pre-shark saves load at dawn of day 1")

func test_boathouse() -> void:
	var e := Empire.new(80)
	check(not e.retire_run(), "cannot retire a run before launch")
	e.start_day()
	check(not e.retire_run(), "cannot retire during work")
	e.meat_count = 1
	e.meat_value = 2.0
	e.sell()
	var report := e.end_day()
	check(report.over and report.scrip_gain == 3 and e.scrip == 3, "even one sale on a losing first day buys an upgrade")
	e = Empire.from_dict(JSON.parse_string(JSON.stringify(e.to_dict())))
	check(e.end_day().is_empty() and e.final_report.scrip == 3 and e.new_run() and e.scrip == 3 and e.run_scrip == 0, "reloading a loss cannot double-credit scrip")
	check(e.buy_upgrade("bucket") and e.scrip == 0 and e.bag_capacity() == 9, "redeem the first loss at the Boathouse")
	e.scrip = 1000
	check(e.buy_lab() and e.buy_factory() and e.train("rakebot") and e.train("shucker") and e.reshell(), "buy permanent courses, robotics and a shell")
	check(e.choose_charter("union") and not e.choose_charter("bogus") and e.hire_cost("deckhand") == 96, "valid charter only, 20% off hires")
	e.pearls = 50
	e.pets = ["hermit", "hermit", "hermit"]
	e.start_day()
	e.meat_count = 40
	e.meat_value = 1000.0
	e.sell()
	report = e.end_day()
	check(report.scrip_gain == 8 and e.end_day().is_empty(), "sales, kitchen and payment credited once")
	var bank := e.scrip
	check(e.hire("deckhand") and e.unlock_zone(1) and e.scrip == bank, "hires and gates use run cash only")
	check(not e.buy_upgrade("rake") and not e.train("shucker") and not e.buy_factory() and not e.reshell() and not e.choose_charter("dry"), "later dawns lock all permanent spending and charters")
	e.equip_best()
	check(not e.toggle_equip(0) and e.hatch("common") == "" and e.fuse("hermit") == "" and e.equipped.is_empty() and e.pearls == 50, "pet roster locks at launch")
	e.start_day()
	e = Empire.from_dict(JSON.parse_string(JSON.stringify(e.to_dict())))
	check(e.charter == "union" and e.run_scrip == 8 and e.scrip == bank and not e.train("deckhand"), "mid-run reload preserves wallet and charter lock")
	e.cash = 0
	e.end_day()
	check(e.new_run() and e.scrip == bank and e.lab and e.factory == 1 and e.train_level("rakebot") == 1 and e.train_level("shucker") == 1 and e.shells == 1, "loss preserves permanent research and the wallet")
	check(e.cash == 0 and e.crew.is_empty() and e.zones_unlocked == 1 and e.charter == "oyster" and e.run_scrip == 0, "cash, crew, charter and coast reset")
	e.choose_charter("dry")
	e.day = 2
	e.hazards = [{"id": "rust", "paid": false}, {"id": "strike", "paid": false}]
	check(e.pay_hazard(0) and e.pay_hazard(1) and e.cash == 0, "Dry dock repairs and resolves strikes without cash")
	check(e.retire_run() and e.at_boathouse() and e.runs == 4 and e.scrip == bank and e.wins == 0 and e.hazards.is_empty(), "retirement at dawn keeps the bank without a bonus or win")
	var old := Empire.from_dict({"version": 3, "phase": "work", "day": 6, "upgrades": {"knife": 7}, "training": {"shucker": 3}, "lab": true, "factory": 2})
	check(old.phase == "work" and old.day == 6 and old.scrip == 0 and old.level("knife") == 7 and old.train_level("shucker") == 3 and old.lab and old.factory == 2, "v3 preserves the active run and grants existing gear permanently")

## Placing crew at dawn: any beach, within its slots; unplaced crew work the best beach.
func test_allocation() -> void:
	print("crew placement")
	var e := Empire.new(81)
	e.day = 2
	e.zones_unlocked = 3
	e.crew = {"deckhand": 5}
	check(int(e.assignment().deckhand[2]) == 5, "by default the crew work the best beach")
	check(e.alloc_move("deckhand", 0, 1) and int(e.assignment().deckhand[0]) == 1 and int(e.assignment().deckhand[2]) == 4, "+ moves one from another beach")
	check(e.alloc_move("deckhand", 2, -1) and e.idle("deckhand") == 1, "- leaves them idle")
	check(e.alloc_move("deckhand", 1, 1) and e.idle("deckhand") == 0 and int(e.assignment().deckhand[1]) == 1, "+ uses idle workers first")
	for i in 10:
		e.alloc_move("deckhand", 0, 1)
	check(int(e.assignment().deckhand[0]) == Catalog.crew_slots(0, "deckhand"), "a beach holds only its slots")
	e.cash = 1e6
	e.hire("deckhand")
	check(int(e.assignment().deckhand[2]) > 0 and e.idle("deckhand") == 0, "a new hire takes the best beach with room")
	e.start_day()
	check(not e.alloc_move("deckhand", 1, 1) and not e.alloc_reset(), "no shuffling crew mid-day")
	e.phase = "prep"
	check(e.alloc_reset() and int(e.assignment().deckhand[2]) == e.owned("deckhand"), "AUTO-PLACE goes back to best beach first")
	check(not e.alloc_move("deckhand", 5, 1), "no placing crew on a locked beach")

## Shenanigans: each one bites the way it says, the payable ones can be sorted at dawn.
func test_hazards() -> void:
	print("shenanigans")
	var e := Empire.new(91)
	e.day = 2
	e.zones_unlocked = 2
	e.crew = {"deckhand": 4, "shucker": 4, "coordinator": 1}
	e.alloc = {"deckhand": _per([2, 2]), "shucker": _per([2, 2])}
	var c1 := e.role_rate("catch", 1)
	e.hazards = [{"id": "tide", "zone": 1, "crew": "", "paid": false}]
	check(e.role_rate("catch", 1) == 0.0 and e.role_rate("shuck", 1) == 0.0 and e.role_rate("catch", 0) > 0.0 and e.flooded(1), "King Tide: nobody works the flooded beach (was %s/s)" % Num.short(c1))
	e.hazards = [{"id": "redtide", "zone": 1, "crew": "", "paid": false}]
	check(is_equal_approx(e.zone_value(1), float(Catalog.zone(1).value) * 0.5) and is_equal_approx(e.zone_value(0), float(Catalog.zone(0).value)), "Red Tide halves one beach's oysters")
	e.hazards = [{"id": "strike", "zone": -1, "crew": "shucker", "paid": false}]
	check(e.shuck_rate() == 0.0 and e.catch_rate() > 0.0, "Union Meeting: the strikers sit")
	e.cash = 0.0
	check(not e.pay_hazard(0), "pizza costs money")
	e.cash = 1e6
	check(e.pay_hazard(0) and e.shuck_rate() > 0.0 and e.cash < 1e6, "pizza ends the strike")
	e.hazards = [{"id": "wedding", "zone": -1, "crew": "", "paid": false}]
	check(is_equal_approx(e.debt_due(), floor(Catalog.debt(e.day) * Catalog.WEDDING_MULT)), "Cousin's Wedding: a bigger payment tonight")
	e.hazards = [{"id": "hangover", "zone": -1, "crew": "", "paid": false}]
	var r0 := e.catch_rate()
	e.start_day()
	check(is_equal_approx(e.catch_rate(), r0 * Catalog.HANGOVER_MULT), "Crew Hangover: slow mornings")
	e.day_left = Catalog.DAY_SECONDS * 0.5
	check(is_equal_approx(e.catch_rate(), r0), "the hangover wears off")
	e.hazards = [{"id": "gulls", "zone": -1, "crew": "", "paid": false}]
	e.crew = {}
	e.crates[0] = 100.0
	e.crate_values[0] = 200.0
	e.tick(10.0)
	check(float(e.crates[0]) < 100.0 and e.day_stolen > 0.0, "Gull Heist: the crates shrink (%s left)" % Num.short(float(e.crates[0])))
	# rolling: nothing early, only trouble that can bite, more of it later
	var early := Empire.new(92)
	early.crew = {"deckhand": 1}
	early.roll_hazards()
	check(early.hazards.is_empty(), "no shenanigans on day 1")
	var counts := {}
	var bad := 0
	var lone := Empire.new(93)
	lone.day = 25
	lone.crew = {"deckhand": 2}
	for i in 400:
		lone.roll_hazards()
		for h in lone.hazards:
			counts[h.id] = int(counts.get(h.id, 0)) + 1
			if str(h.id) in ["tide", "rust"] or (str(h.id) == "strike" and str(h.crew) != "deckhand"):
				bad += 1
	check(bad == 0, "only trouble that can bite (no tide with one beach, no rust without robots)")
	check(counts.size() >= 4, "a variety of shenanigans (%s)" % str(counts.keys()))
	var multi := 0
	for i in 200:
		lone.roll_hazards()
		if lone.hazards.size() > 1:
			multi += 1
	check(multi > 0, "late days can stack trouble (%d/200)" % multi)

## Old Gus's table: craps (pass line) and casino War rules, and the bet cap (today's haul).
func test_gamble() -> void:
	print("gambling")
	var e := Empire.new(101)
	check(e.gamble_max() == 0.0, "no gambling at dawn")
	e.start_day()
	check(e.gamble_max() == 0.0, "no haul, no game")
	e.cash = 5000.0
	e.day_hand = 300.0
	e.day_crew = 200.0
	check(is_equal_approx(e.gamble_max(), 500.0), "bet up to 100%% of today's haul (%s)" % Num.cash(e.gamble_max()))
	e.cash = 120.0
	check(is_equal_approx(e.gamble_max(), 120.0), "never more than you have")
	e.cash = 1000.0
	e.gamble_settle(-250.0)
	e.gamble_settle(100.0)
	check(is_equal_approx(e.cash, 850.0) and is_equal_approx(e.day_gamble, -150.0), "wins and losses hit the bank and the day's tally")
	e.day_left = 0.0
	var rep := e.end_day()
	check(is_equal_approx(float(rep.gamble), -150.0) and is_equal_approx(float(rep.earned), 500.0), "the report shows the table separately from the day's earnings")
	# craps
	var c := CrapsGame.new()
	c.bet = 100.0
	var r := c.resolve(3, 4)
	check(r.result == "win" and float(r.delta) == 100.0 and bool(r.done), "come-out 7: a natural, even money")
	r = c.resolve(5, 6)
	check(r.result == "win", "come-out 11 wins")
	for d in [[1, 1], [1, 2], [6, 6]]:
		r = c.resolve(int(d[0]), int(d[1]))
		check(r.result == "lose" and float(r.delta) == -100.0, "come-out %d is craps" % (int(d[0]) + int(d[1])))
	r = c.resolve(4, 2)
	check(r.result == "point" and c.point == 6 and c.busy and float(r.delta) == 0.0, "come-out 6 sets the point")
	r = c.resolve(5, 3)
	check(r.result == "roll" and c.busy and c.point == 6, "an 8 does nothing while the point is 6")
	r = c.resolve(1, 5)
	check(r.result == "win" and float(r.delta) == 100.0 and not c.busy and c.point == 0, "hit the point: win")
	c.resolve(5, 5)
	r = c.resolve(3, 4)
	check(r.result == "lose" and float(r.delta) == -100.0 and not c.busy, "seven out: lose")
	c.resolve(4, 5)
	check(is_equal_approx(c.forfeit(), -100.0) and not c.busy and c.point == 0, "walking away on a point forfeits the bet")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var wins := 0
	var rounds := 0
	var net := 0.0
	var cg := CrapsGame.new()
	cg.bet = 1.0
	for i in 40000:
		var rr := cg.act("shoot", rng)
		if bool(rr.done):
			rounds += 1
			net += float(rr.delta)
			if float(rr.delta) > 0.0:
				wins += 1
	var wr := float(wins) / float(rounds)
	check(wr > 0.47 and wr < 0.515, "the pass line wins about 49%% (%.3f over %d rounds)" % [wr, rounds])
	# war
	var w := WarGame.new()
	w.bet = 100.0
	r = w.resolve_deal(12, 3)          # A vs 5
	check(r.result == "win" and float(r.delta) == 100.0 and WarGame.rank(12) == 14, "high card wins, aces high")
	r = w.resolve_deal(13 + 2, 26 + 9) # 4 of hearts vs J of diamonds
	check(r.result == "lose" and float(r.delta) == -100.0, "low card loses")
	r = w.resolve_deal(5, 13 + 5)      # 7 vs 7
	check(r.result == "tie" and w.tied and w.busy and not bool(r.done), "a tie asks: war or surrender")
	check(w.actions(true).size() == 2 and w.actions(false).size() == 1, "going to war needs cash for the doubled bet")
	r = w.act("surrender", rng)
	check(float(r.delta) == -50.0 and not w.busy, "surrender costs half")
	w.resolve_deal(5, 13 + 5)
	r = w.resolve_war(9, 9)
	check(r.result == "win" and float(r.delta) == 100.0, "war: a tie or better wins the raise, the first bet pushes")
	w.resolve_deal(5, 13 + 5)
	r = w.resolve_war(2, 9)
	check(r.result == "lose" and float(r.delta) == -200.0, "war lost: both bets gone")
	w.resolve_deal(5, 13 + 5)
	r = w.act("war", rng)
	check(r.has("burned") and (r.burned as Array).size() == 3 and not w.busy, "going to war burns three cards")
	var w2 := WarGame.new()
	var seen := {}
	for i in 60:
		var dr := w2.act("deal", rng)
		if w2.tied:
			w2.act("surrender", rng)
		seen[dr.player] = true
		seen[dr.dealer] = true
	check(seen.size() > 45, "the deck reshuffles and deals all sorts (%d different cards)" % seen.size())
	check(Gamble.GAMES.all(func(g: Array) -> bool: return Gamble.make(str(g[0])) != null), "every listed game can be made")

## Old Gus's blackjack: hand values, naturals, busts, Gus standing on 17, doubles and pushes.
func test_blackjack() -> void:
	# cards: c % 13 → 0 = "2" ... 8 = "10", 9-11 = J Q K, 12 = A
	var ace := 12
	var king := 11
	check(BlackjackGame.hand_value([ace, king]) == 21 and BlackjackGame.natural([ace, king]), "ace + king is a natural 21")
	check(BlackjackGame.hand_value([ace, ace, 7]) == 21 and BlackjackGame.hand_value([king, 10, 3]) == 25, "aces soften to 1 when needed; faces are 10")
	var g := BlackjackGame.new()
	g.bet = 100.0
	var r := g.start([ace, 0, king, 1])
	check(bool(r.done) and r.result == "win" and float(r.delta) == 150.0 and bool(r.reveal), "a natural pays 3 to 2 and Gus shows his card")
	g = BlackjackGame.new()
	g.bet = 100.0
	r = g.start([8, 0, 7, 1])                 # you 19, Gus 2 + 3
	check(g.busy and r.result == "turn" and not bool(r.reveal) and g.actions(true).size() == 3, "a live hand offers hit, stand and double down")
	r = g.hit(5)                              # + 7 = 26
	check(r.result == "lose" and float(r.delta) == -100.0 and not g.busy, "over 21 busts")
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var stands := true
	var wins := 0.0
	for i in 400:
		g = BlackjackGame.new()
		g.bet = 10.0
		r = g.act("deal", rng)
		if g.busy:
			r = g.act("stand", rng)
			stands = stands and (BlackjackGame.hand_value(g.dealer) >= 17)
		wins += float(r.delta)
	check(stands, "Gus always draws to 17")
	check(wins < 0.0, "standing on everything loses over time (%s over 400 hands)" % Num.cash(wins))
	g = BlackjackGame.new()
	g.bet = 100.0
	g.start([8, 8, 0, 7])                     # you 12, Gus 19
	r = g.act("double", rng)
	check(not g.busy and absf(float(r.delta)) in [0.0, 200.0] and g.player.size() == 3, "doubling down doubles the stake for exactly one card")
	g = BlackjackGame.new()
	g.bet = 100.0
	g.start([8, 8, 7, 7])                     # 19 v 19
	r = g.act("stand", rng)
	check(r.result == "push" and float(r.delta) == 0.0, "equal hands push")
	g = BlackjackGame.new()
	g.bet = 50.0
	g.start([8, 0, 7, 1])
	check(g.forfeit() == -50.0 and not g.busy, "walking out mid-hand loses the bet")
	check(Gamble.make("blackjack") is BlackjackGame, "blackjack is on Gus's table")
func test_workday() -> void:
	var e := Empire.new(131)
	e.choose_charter("union")
	e.crew = {"deckhand": 1}
	e.start_day()
	e.start_event("pearl_storm")
	for i in 4:
		e.catch_oyster(0)
	for i in 5:
		e.shuck_hit(true)
	var base := float(Catalog.crew("deckhand").rate)
	check(e.rally_left == 30.0 and is_equal_approx(e.catch_rate(), base * 1.5), "a five-stab PERFECT streak rallies the crew")
	e.tick(8.0)
	var resumed := Empire.from_dict(JSON.parse_string(JSON.stringify(e.to_dict())))
	check(resumed.shuck_zone == 0 and resumed.shuck_hp == e.shuck_hp and resumed.perfect_streak == 5, "reload preserves a half-open oyster and the streak")
	check(resumed.rally_left == 22.0 and resumed.event_id == "pearl_storm" and resumed.rng.state == e.rng.state, "resume preserves rally, tide and random sequence")
	resumed.tick(22.0)
	check(is_equal_approx(resumed.catch_rate(), base), "the crew rally expires")
	resumed.deposit_bin()
	check(not resumed.shuck_hit(true).ok, "depositing a partial oyster cannot make duplicate meat")
	e.crate_values[0] = 1000.0
	e.crates[0] = 500.0
	e.sell()
	check(e.hand_delivered == 4, "selling a crew crate does not fill the kitchen order")
	e.meat_count = 36
	e.meat_value = 72.0
	var expected_tip := e.order_tip()
	check(is_equal_approx(e.sell(), 72.0 + expected_tip) and e.stats.orders == 1, "first 40 hand-delivered meat earn a %s tip" % Num.cash(expected_tip))
	e.meat_count = 40
	e.meat_value = 80.0
	check(e.sell() == 80.0, "no double tipping")
	e.end_day()
	check(e.debt_due() == floor((e.day_hand + e.day_crew) * Catalog.SHARK_SHARE), "the shark remembers the best sales day")
	e.start_day()
	check(e.hand_delivered == 0, "a fresh order each day")
	e.day_hand = 100.0
	e.table_forfeit = -100.0
	var exited := Empire.from_dict(e.to_dict())
	check(exited.cash == e.cash - 100.0 and exited.gamble_max() == 0.0 and Empire.from_dict(exited.to_dict()).cash == exited.cash, "an abandoned bet is paid once and cannot consume yesterday's bank")

## Six independent save slots. No grants: each attempt spends only prior earnings.
func test_pacing() -> void:
	print("pacing (simulated player, %s days)" % Num.duration(Catalog.DAY_SECONDS))
	for i in 6:
		var seed_value := 1000 + i
		var e := Empire.new(seed_value)
		for attempt in 10:
			if attempt > 0:
				e = Empire.from_dict(JSON.parse_string(JSON.stringify(e.to_dict())))
				if not e.new_run():
					break
				_bot_boathouse(e)
			var run := _bot_run(e, seed_value, i == 0)
			if attempt == 0:
				check(not run.won and e.scrip >= 3, "slot %d loses its first run with spendable scrip" % seed_value)
				if i == 0:
					check(float(run.day1) * 0.5 > Catalog.debt(1), "half the first day's haul covers the shark")
					check(int(run.marks.get("deckhand", 99)) <= 8 and int(run.marks.get("zone2", 99)) <= 8, "first hire and Rocky Point within a week")
			if run.won:
				break
		check(e.phase == "won" and e.runs >= 3 and e.lab and e.zones_unlocked == 8, "slot %d builds up over multiple runs and clears the loan at Golden Atoll" % seed_value)

func _bot_boathouse(e: Empire) -> void:
	while e.pearls >= 40:
		e.hatch("rare")
	while e.pets.size() < 3 and e.pearls >= 5:
		e.hatch("common")
	e.equip_best()
	for lv in 3:
		for id in ["rake", "bucket", "knife", "quality"]:
			if e.level(id) <= lv:
				e.buy_upgrade(id)
	if not e.lab:
		e.buy_lab()
	if e.lab:
		e.choose_charter("dry")
		e.buy_factory()
	e.reshell()
	for lv in 12:
		for id in ["warehouse", "quality", "rake", "knife", "bucket"]:
			if e.level(id) <= lv:
				e.buy_upgrade(id)
		for id in ["deckhand", "shucker", "rakebot", "shuckbot", "selldrone"]:
			if e.train_level(id) <= lv:
				e.train(id)

func _bot_run(e: Empire, seed_value: int, verbose: bool) -> Dictionary:
	var actions := RandomNumberGenerator.new()
	actions.seed = seed_value + (e.runs - 1) * 100
	var marks := {}
	var day1 := 0.0
	var won := false
	var last_earned := 0.0
	while e.day <= 200:
		e.alloc_reset()
		for i in e.hazards.size():
			e.pay_hazard(i)
		_bot_dodge_tide(e)
		_bot_spend(e, last_earned)
		if e.cash >= e.loan_left:
			e.pay_loan(e.loan_left)
			won = true
			break
		e.start_day()
		var phase := "catch"
		var walk := 18.0 if e.day == 1 else 0.0
		var dt := 1.0
		var clicks_per_s := 6.5
		var stab_credit := 0.0
		while true:
			var r := e.tick(dt)
			if walk > 0.0:
				walk -= dt
			elif phase == "catch":
				var z := e.best_zone()
				if e.flooded(z):
					z = maxi(0, z - 1)
				var per := ceilf(e.zone_hp(z) / e.rake_damage()) / clicks_per_s + 0.4
				var n := int(dt / per) + (1 if actions.randf() < fmod(dt / per, 1.0) else 0)
				for i in n:
					if not e.catch_oyster(z):
						break
				if e.bag_full():
					phase = "shuck"
					walk = 3.5
			elif phase == "shuck":
				stab_credit += 1.35 * dt
				while stab_credit >= 1.0:
					stab_credit -= 1.0
					e.shuck_hit(actions.randf() < (0.78 if seed_value % 2 == 0 else 0.84))
				if not e.has_oysters():
					phase = "sell"
					walk = 3.0
			elif phase == "sell":
				e.sell()
				phase = "catch"
				walk = 4.5
			if bool(r.day_over):
				if e.meat_count > 0 or e.crate_total() > 0.0:
					e.sell()
				break
		if e.day == 1:
			day1 = e.day_hand + e.day_crew
		var d := e.day
		var earned := e.day_hand + e.day_crew
		last_earned = earned
		var rep := e.end_day()
		if (verbose and (d <= 3 or d % 5 == 0)) or bool(rep.over):
			print("     day %3d  earned %-9s due %-9s bank %-9s crew %d  zones %d  %s" % [d, Num.cash(earned), Num.cash(float(rep.due)), Num.cash(float(rep.bank_after)), _crew_count(e), e.zones_unlocked, ", ".join((rep.hazards as Array).map(func(h: Dictionary) -> String: return str(h.id)))])
		for k in [["zone2", e.zones_unlocked >= 2], ["deckhand", e.owned("deckhand") > 0], ["zone3", e.zones_unlocked >= 3],
				["coordinator", e.owned("coordinator") > 0], ["zone4", e.zones_unlocked >= 4], ["lab", e.lab], ["zone6", e.zones_unlocked >= 6], ["zone8", e.zones_unlocked >= 8]]:
			if k[1] and not marks.has(k[0]):
				marks[k[0]] = d
		if bool(rep.over) or bool(rep.won):
			won = bool(rep.won)
			break
	if verbose:
		print("     milestones (day): %s" % str(marks))
		print("     %s on day %d (%s of play), loan left %s" % ["WON" if won else "knees broken", e.day, Num.duration(float(e.day) * Catalog.DAY_SECONDS), Num.cash(e.loan_left)])
	print("     slot %d run %d: %s day %d | beaches %d | crew %d | pets x%.2f | +%d scrip | factory %d" % [seed_value, e.runs, "WON" if won else "lost", e.day, e.zones_unlocked, _crew_count(e), e.pet_mult(), e.run_scrip, e.factory])
	return {"days": e.day, "won": won, "marks": marks, "day1": day1}

## Move everyone off a flooded beach onto the best beaches with room.
func _bot_dodge_tide(e: Empire) -> void:
	var h := e.hazard_of("tide")
	if h.is_empty():
		return
	var z := int(h.zone)
	for c in Catalog.CREW:
		var id := str(c.id)
		while int(e.assignment()[id][z]) > 0:
			e.alloc_move(id, z, -1)
			for to in range(e.zones_unlocked - 1, -1, -1):
				if to != z and e.alloc_move(id, to, 1):
					break

func _crew_count(e: Empire) -> int:
	var n := 0
	for v in e.crew.values():
		n += int(v)
	return n

func _bot_spend(e: Empire, last_earned := 0.0) -> void:
	# keep back part of tonight's payment: the day's work should cover the rest
	if e.at_boathouse() or e.cash >= e.loan_left:
		return
	var spiked := e.haul_floor > Catalog.debt(e.day)
	var reserve := e.debt_due() * (0.9 if (e.has_hazard("wedding") or e.hazards.size() >= 2) else (0.75 if spiked else 0.5))
	var guard := 0
	while guard < 400:
		guard += 1
		var budget := e.cash - reserve
		if guard == 1 and e.zones_unlocked == Catalog.ZONES.size() and budget > 0.0:
			reserve = maxf(reserve, e.cash * 0.8)
			budget = e.cash - reserve
		if e.zones_unlocked < Catalog.ZONES.size() and budget >= e.zone_cost(e.zones_unlocked):
			e.unlock_zone(e.zones_unlocked)
			continue
		# Save for Golden Atoll instead of filling low-value beaches with surplus hires.
		if e.zones_unlocked == 7 and e.owned("rakebot") >= 20 and e.owned("shuckbot") >= 20 and e.owned("selldrone") >= 12:
			return
		var options: Array = []
		for c in Catalog.CREW:
			if (not c.robot or e.lab) and e.free_slots(c.id) > 0:
				options.append([e.hire_cost(c.id), c.id])
		options.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		if options.is_empty() or budget < float(options[0][0]):
			return
		# keep a little saved for the next gate
		var next_gate := e.zone_cost(e.zones_unlocked) if e.zones_unlocked < Catalog.ZONES.size() else INF
		if next_gate < budget + 0.8 * last_earned and float(options[0][0]) > budget * 0.25:
			return
		if not e.hire(str(options[0][1])):
			return
