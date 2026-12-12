extends Node3D
class_name OysterBed
## A patch of tidal mud that keeps growing oysters back.

signal oyster_raked(pickup: OysterPickup)

const RESPAWN := 3.5

var zone_i := 0
var size := Vector2(36, 7)
var slots := 14
var spots: Array[Vector3] = []
var live: Array = []        # OysterPickup or null per slot
var timers: Array[float] = []
var flood: MeshInstance3D     # King Tide: the bed sits under a sheet of seawater

func setup(z: int, area: Vector2, count: int) -> void:
	zone_i = z
	size = area
	slots = count

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + zone_i
	for i in slots:
		# A dense patch at the boardwalk opening and spaced rows further out.
		var p := Vector3(-13.7 + (i % 3) * 1.75, 0, 3.5 - (i / 3) * 1.65)
		if i >= 6:
			p = Vector3(-16.0 + (i - 6) * 2.5, 0, rng.randf_range(-3.8, -1.0 if i < 10 else 3.5))
		p.x += rng.randf_range(-0.18, 0.18)
		spots.append(p)
		live.append(null)
		timers.append(rng.randf_range(0.0, 0.6))
		# a little mud mound under each spot
		var mound := MeshFactory.cylinder(0.55, 0.06, Catalog.zone(zone_i).sand.darkened(0.35), p + Vector3(0, 0.02, 0))
		add_child(mound)

func _process(dt: float) -> void:
	var frenzy := Game.empire != null and Game.empire.event_id == "frenzy"
	var flooded := Game.empire != null and Game.empire.flooded(zone_i)
	_show_flood(flooded, dt)
	if flooded:
		# the tide washes the bed out: nothing to rake here today
		for i in slots:
			if live[i] != null and is_instance_valid(live[i]):
				(live[i] as Node).queue_free()
			live[i] = null
			timers[i] = randf_range(0.5, RESPAWN)
		return
	for i in slots:
		if live[i] != null and is_instance_valid(live[i]):
			continue
		live[i] = null
		timers[i] -= dt * (8.0 if frenzy else 1.0)
		if timers[i] <= 0.0:
			_spawn(i)

func _spawn(i: int) -> void:
	var o := OysterPickup.new()
	o.setup(zone_i, float(Catalog.zone(zone_i).hp))
	o.position = spots[i] + Vector3(0, 0.1, 0)
	o.raked.connect(func(p: OysterPickup) -> void:
		live[i] = null
		timers[i] = RESPAWN
		oyster_raked.emit(p))
	add_child(o)
	live[i] = o

func _show_flood(on: bool, dt: float) -> void:
	if flood == null:
		if not on:
			return
		flood = MeshFactory.box(Vector3(size.x + 6.0, 0.08, size.y + 4.0), Color(0.18, 0.34, 0.42))
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.16, 0.32, 0.4, 0.82)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.15
		flood.material_override = mat
		flood.position = Vector3(0, -0.2, 0)
		add_child(flood)
	var target := 0.45 if on else -0.3
	flood.position.y = move_toward(flood.position.y, target, dt * 0.5)
	flood.visible = flood.position.y > -0.25

func oysters() -> Array:
	var out := []
	for o in live:
		if o != null and is_instance_valid(o) and not o.dead:
			out.append(o)
	return out
