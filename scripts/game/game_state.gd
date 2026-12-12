extends Node
## Autoload "Game": owns the Empire, saving, autosave, and the
## signals the HUD listens to. Every purchase goes through here so it gets a sound + toast.

signal changed
signal toast(text: String, color: Color)
signal banner(title: String, subtitle: String, color: Color)
signal sold(amount: float, hand_sale: bool)
signal pet_hatched(id: String)
signal zone_unlocked(i: int)
signal day_started
signal day_ended(report: Dictionary)
signal day_ending     # just before the shark settles (an unfinished bet gets forfeited)
signal run_reset

const AUTOSAVE := 20.0
## Flags that start a throwaway dev session straight into the game (no title screen, no saving).
const DEV_FLAGS := ["--fresh", "--integration", "--demo", "--at-bench", "--pause", "--dawn", "--report", "--boathouse"]
## also any --look= --menu= --shot= --gamble= flag

var empire: Empire
var store := SaveStore.new()
var active_slot := -1            # save slot being played (-1 = none / unsaved dev session)
var in_session := false          # false = sitting on the title screen
var meta: Dictionary = {}        # slot name, created, last_played, play_time
var save_enabled := true
var _autosave_t := 0.0
var _play_accum := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	empire = Empire.new()           # also the empty backdrop behind the title screen
	var args := OS.get_cmdline_user_args()
	var dev := false
	for a in args:
		if a in DEV_FLAGS or a.begins_with("--look=") or a.begins_with("--menu=") or a.begins_with("--shot=") or a.begins_with("--gamble="):
			dev = true
	if not OS.is_debug_build():
		dev = false
	if dev:
		save_enabled = false
		in_session = not "--title" in args
	else:
		store.migrate_legacy()

# ------------------------------------------------------------------ save slots
func has_saves() -> bool:
	return not store.list().is_empty()

## Title screen "Continue": the most recently played slot.
func continue_latest() -> bool:
	var s := store.latest()
	return s >= 0 and load_slot(s)

func load_slot(slot: int) -> bool:
	var data := store.read(slot)
	if data.is_empty():
		push_warning("SHUCK: save slot %d unreadable" % slot)
		return false
	empire = Empire.from_dict(data.get("empire", {}))
	meta = data.get("meta", {})
	active_slot = slot
	in_session = true
	_reset_session()
	# No offline earnings any more: the day clock IS the game. A day in progress resumes where it was.
	return true

## Title screen "New Game": a fresh empire in the next free slot (never overwrites a save).
func new_game() -> int:
	var slot := store.next_free()
	var now := Time.get_unix_time_from_system()
	empire = Empire.new()
	meta = {"name": "Save %d" % slot, "created": now, "last_played": now, "play_time": 0.0}
	active_slot = slot
	in_session = true
	_reset_session()
	Settings.tutorial_done = false
	Settings.tutorial_step = 0
	Settings.save()
	write_save()
	return slot

func delete_slot(slot: int) -> void:
	store.delete(slot)

## Back to the title screen: save, then forget the session.
func end_session() -> void:
	write_save()
	in_session = false
	active_slot = -1
	meta = {}
	empire = Empire.new()
	_reset_session()

func _reset_session() -> void:
	_autosave_t = 0.0
	_play_accum = 0.0

func write_save() -> void:
	if not save_enabled or empire == null or not in_session or active_slot < 0:
		return
	var now := Time.get_unix_time_from_system()
	empire.last_seen = now
	meta["last_played"] = now
	meta["play_time"] = float(meta.get("play_time", 0.0)) + _play_accum
	_play_accum = 0.0
	if not store.write(active_slot, empire, meta):
		push_error("SHUCK: failed to write slot %d" % active_slot)
		toast.emit("Save failed. Check free space and folder permissions.", UiKit.RED)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		write_save()

func _process(dt: float) -> void:
	if empire == null or not in_session:
		return
	if get_tree().paused:
		return
	_play_accum += dt
	if empire.phase != "work":
		return     # dawn / game over: the clock and the crew wait for you
	var r := empire.tick(dt)
	if bool(r.day_over):
		_end_day()
		return
	if str(r.event_started) != "":
		for e in Catalog.EVENTS:
			if e.id == r.event_started:
				banner.emit(str(e.name), str(e.desc), e.color)
				Sfx.play("fanfare", -4.0)
	if str(r.event_ended) != "":
		toast.emit("Event over", Color(0.8, 0.8, 0.8))
	_autosave_t += dt
	if _autosave_t >= AUTOSAVE:
		_autosave_t = 0.0
		write_save()

# ------------------------------------------------------------------ the day
func choose_charter(id: String) -> bool:
	if not empire.choose_charter(id):
		return false
	Sfx.play("stamp", -8.0)
	changed.emit()
	write_save()
	return true

func start_day() -> bool:
	if not empire.start_day():
		return false
	Sfx.play("door", -4.0)
	Sfx.play("gull", -8.0)
	day_started.emit()
	changed.emit()
	write_save()
	return true

func _end_day(skipped := 0.0) -> void:
	day_ending.emit()
	var rep := empire.end_day()
	rep["skipped"] = skipped
	day_ended.emit(rep)
	changed.emit()
	write_save()

## A round at Old Gus's table settled (+ won, - lost).
func gamble_settle(delta: float) -> void:
	empire.gamble_settle(delta)
	if delta > 0.0:
		Sfx.play("money", -3.0)
	else:
		Sfx.play("fail", -6.0, 0.8)
	changed.emit()

## Hold-to-skip: once tonight is covered, fast-forward the crew through the rest of the day.
func skip_day() -> bool:
	if not empire.can_skip_day():
		Sfx.play("fail", -10.0)
		if empire.phase == "work":
			toast.emit("Not yet. You're %s short of tonight's payment." % Num.cash(empire.debt_short()), Color(1, 0.55, 0.45))
		return false
	var secs := empire.fast_forward()
	Sfx.play("swing", -6.0, 0.7)
	_end_day(secs)
	return true

## Dev/test: end the working day right now.
func force_end_day() -> void:
	if empire.phase == "work":
		empire.day_left = 0.0
		_end_day()

func new_run() -> bool:
	if not empire.new_run():
		return false
	_return_to_boathouse()
	return true

func retire_run() -> bool:
	if not empire.retire_run():
		return false
	_return_to_boathouse()
	return true

func _return_to_boathouse() -> void:
	Sfx.play("splash", -4.0)
	run_reset.emit()
	changed.emit()
	write_save()

func pay_loan(amount: float) -> float:
	var p := empire.pay_loan(amount)
	if p > 0.0:
		Sfx.play("money", -2.0)
		if empire.phase == "won":
			day_ended.emit(empire.final_report)
		toast.emit("Paid %s off the loan. %s to go." % [Num.cash(p), Num.cash(empire.loan_left)], UiKit.GOLD)
		changed.emit()
		write_save()
	else:
		Sfx.play("fail", -10.0)
	return p

func pay_hazard(i: int) -> bool:
	if empire.pay_hazard(i):
		Sfx.play("coin", -4.0)
		var h: Dictionary = empire.hazards[i]
		toast.emit("Pizza's here. The strike is over." if str(h.id) == "strike" else "The repair guy oiled every robot.", UiKit.GREEN)
		changed.emit()
		return true
	_shut_or_fail()
	return false

func alloc_move(id: String, zone_i: int, delta: int) -> bool:
	if empire.alloc_move(id, zone_i, delta):
		Sfx.play("click", -10.0, 1.1 if delta > 0 else 0.9)
		changed.emit()
		return true
	Sfx.play("fail", -12.0)
	return false

func alloc_reset(id := "") -> void:
	if empire.alloc_reset(id):
		Sfx.play("click", -8.0)
		changed.emit()

## A purchase was refused: say why if it's because the shops are shut.
func _shut_or_fail() -> void:
	Sfx.play("fail", -10.0)
	if not empire.shop_open() and empire.phase == "work":
		toast.emit("Hire at dawn. Upgrade before the next run.", Color(1, 0.6, 0.45))

# ------------------------------------------------------------------ actions (UI + world call these)
func do_sell() -> float:
	var covered := empire.can_skip_day()
	var hand_sale := empire.meat_count > 0
	var pending := empire.hand_delivered < Catalog.ORDER_SIZE
	var v := empire.sell()
	var filled := pending and empire.hand_delivered == Catalog.ORDER_SIZE
	if filled:
		banner.emit("ORDER FILLED", "The kitchen tipped you %s" % Num.cash(empire.order_tip()), UiKit.GOLD)
	if v > 0.0:
		if filled or (not covered and empire.can_skip_day()):
			Sfx.play("paid", -4.0)
		elif hand_sale:
			Sfx.play("money", -5.0)
		else:
			Sfx.play("coin", -13.0)
		sold.emit(v, hand_sale)
		changed.emit()
	return v

func buy_upgrade(id: String) -> bool:
	if empire.buy_upgrade(id):
		Sfx.play("coin", -4.0, 1.0 + randf() * 0.1)
		toast.emit("%s → Lv %d" % [Catalog.upgrade(id).name, empire.level(id)], Color(0.5, 0.9, 1.0))
		changed.emit()
		write_save()
		return true
	_shut_or_fail()
	return false

func hire(id: String, count := 1) -> bool:
	var hired := 0
	for i in count:
		if not empire.hire(id):
			break
		hired += 1
	if hired > 0:
		Sfx.play("coin", -4.0, 0.9)
		toast.emit("Hired %d × %s! (%d total)" % [hired, Catalog.crew(id).name, empire.owned(id)], Color(1.0, 0.85, 0.4))
		changed.emit()
		return true
	_shut_or_fail()
	return false

func train(id: String) -> bool:
	if empire.train(id):
		Sfx.play("coin", -4.0, 1.1)
		var c := Catalog.crew(id)
		toast.emit("%s %s Lv %d: x%s speed" % [c.name, "firmware" if bool(c.robot) else "training", empire.train_level(id), Num.short(empire.train_mult(id))], Color(0.55, 0.9, 0.85))
		changed.emit()
		write_save()
		return true
	_shut_or_fail()
	return false

## Dump the bucket into the crew Dock Bin. Returns how many went in.
func deposit_bin(zone_i := 0) -> int:
	var n := empire.deposit_bin(zone_i)
	if n > 0:
		Sfx.play("thud", -4.0)
		Sfx.play("pop", -8.0, 0.8)
		var who := "" if empire.role_rate("shuck", zone_i) > 0.0 else "  (no Shuckers work this beach yet)"
		toast.emit("Dumped %d oyster%s in the %s Dock Bin%s" % [n, "" if n == 1 else "s", Catalog.zone(zone_i).name, who], Color(0.55, 0.85, 0.95))
		changed.emit()
	elif empire.has_oysters():
		Sfx.play("fail", -10.0)
		toast.emit("Dock Bin is full. Upgrade the Warehouse.", Color(1, 0.5, 0.4))
	else:
		Sfx.play("beep", -12.0)
		toast.emit("Your bucket is empty. Rake some oysters first.", Color(0.8, 0.8, 0.8))
	return n

func buy_lab() -> bool:
	if empire.buy_lab():
		Sfx.play("fanfare", -2.0)
		banner.emit("ROBOTICS LAB BUILT", "Hire robots at dawn on every run", Color(0.3, 1.0, 1.0))
		changed.emit()
		write_save()
		return true
	_shut_or_fail()
	return false

func buy_factory() -> bool:
	if empire.buy_factory():
		Sfx.play("fanfare", -2.0)
		toast.emit("Mega-Factory Lv %d: robots x%s" % [empire.factory, Num.short(empire.robot_mult())], Color(0.3, 1.0, 1.0))
		changed.emit()
		write_save()
		return true
	_shut_or_fail()
	return false

func unlock_zone(i: int) -> bool:
	if empire.unlock_zone(i):
		Sfx.play("fanfare", -2.0)
		banner.emit("%s UNLOCKED!" % str(Catalog.zone(i).name).to_upper(), "%s live here" % Catalog.zone(i).oyster, Catalog.zone(i).accent)
		zone_unlocked.emit(i)
		changed.emit()
		write_save()
		return true
	_shut_or_fail()
	return false

func reshell() -> bool:
	if empire.reshell():
		Sfx.play("fanfare", 0.0, 0.8)
		banner.emit("GOLDEN SHELL", "%d shells  ·  sales ×%s forever" % [empire.shells, Num.short(empire.shell_mult())], UiKit.GOLD)
		changed.emit()
		write_save()
		return true
	_shut_or_fail()
	return false

func hatch(clam_id: String) -> String:
	var id := empire.hatch(clam_id)
	if id == "":
		_shut_or_fail()
		return ""
	var p := Catalog.pet(id)
	var rar: Dictionary = Catalog.RARITIES[int(p.rarity)]
	Sfx.play("plink", -2.0)
	if int(p.rarity) >= 4:
		Sfx.play("fanfare", -2.0)
	banner.emit("YOU GOT: %s!" % str(p.name).to_upper(), "%s  ·  x%s cash" % [rar.name, Num.short(float(p.mult))], rar.color)
	changed.emit()
	pet_hatched.emit(id)
	write_save()
	return id

func toggle_pet(i: int) -> void:
	if not empire.at_boathouse():
		return
	if not empire.toggle_equip(i):
		toast.emit("Only %d pets can follow you" % Catalog.PET_SLOTS, Color(1, 0.5, 0.4))
		return
	changed.emit()
	write_save()

func equip_best() -> void:
	if not empire.at_boathouse():
		return
	empire.equip_best()
	changed.emit()
	write_save()

func fuse(id: String) -> void:
	var t := empire.fuse(id)
	if t != "":
		Sfx.play("fanfare", -3.0)
		toast.emit("Fused into %s!" % Catalog.pet(t).name, Catalog.RARITIES[int(Catalog.pet(t).rarity)].color)
		changed.emit()
		write_save()
