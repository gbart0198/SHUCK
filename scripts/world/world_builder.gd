extends RefCounted
class_name WorldBuilder
## The coast: eight zones laid end to end along +X, each with a tidal mudflat, a shucking
## shack and a sell dock, joined by one long boardwalk and separated by gates you buy open.
## Art follows the original pier look: low-poly primitives, fog, dusk palettes, warm lamps.

const DEPTH_MIN := -15.0
const DEPTH_MAX := 31.0

static func zone_x(i: int) -> float:
	return float(i) * Catalog.ZONE_WIDTH

static func zone_spawn(i: int) -> Vector3:
	return Vector3(zone_x(i) + 9.5, 0.5, 2.5)

static func zone_at(x: float) -> int:
	return clampi(int(floor(x / Catalog.ZONE_WIDTH)), 0, Catalog.ZONES.size() - 1)

static func build(parent: Node3D) -> Dictionary:
	var refs := {"beds": [], "stations": [], "gates": {}, "yards": []}
	var root := Node3D.new()
	root.name = "World"
	parent.add_child(root)
	_environment(root, refs)
	var n := Catalog.ZONES.size()
	var total_w := Catalog.ZONE_WIDTH * float(n)
	_wall(root, Vector3(-1.0, 5, 8), Vector3(2, 10, 50))
	_wall(root, Vector3(total_w + 1.0, 5, 8), Vector3(2, 10, 50))
	_wall(root, Vector3(total_w * 0.5, 5, DEPTH_MAX + 1.0), Vector3(total_w + 4, 10, 2))
	_wall(root, Vector3(total_w * 0.5, 5, -13.5), Vector3(total_w + 4, 10, 1))
	# dunes / cliffs at the ends and along the back so the fog has something to swallow
	_shoreline(root, total_w)
	_headlands(root, total_w)
	for i in n:
		_zone(root, i, refs)
	_boardwalk(root, total_w)
	_hub(root, refs)
	return refs

## Two uneven dune lines, with wind-bent spruce silhouettes between the roofs.
static func _headlands(root: Node3D, width: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 572
	for k in range(-1, int(width / 8.0) + 2):
		var x := k * 8.0
		var sand: Color = Catalog.zone(zone_at(x)).sand
		var rock := Color("3b4952").lerp(sand, 0.24)
		var high := rng.randf_range(5.0, 13.0)
		var far := MeshFactory.loft([[-1, 17, 11], [high * 0.51, 11, 8, 1.8], [high, 2.74, 3.7, 3]], rock, Vector3(x, 0, 48), Vector3(0, rng.randf_range(-0.7, 0.7), 0), 8)
		root.add_child(far)
		var h := rng.randf_range(2.1, 4.7)
		var dune := MeshFactory.loft([[-1, 10, 6], [h * 0.72, 6.2, 4.4, 0.5], [h, 3.3, 2.9, 1.3]], sand.lerp(rock, 0.59), Vector3(x, 0, 34.9), Vector3(0, rng.randf_range(-0.28, 0.28), 0), 9)
		root.add_child(dune)
		for j in rng.randi_range(0, 3):
			var pine := Node3D.new()
			pine.position = Vector3(x + rng.randf_range(-3.3, 3.3), h * 0.67, 34.6 + j * 0.64)
			pine.rotation.z = rng.randf_range(-0.19, 0.04)
			pine.scale = Vector3.ONE * rng.randf_range(0.57, 1.34)
			root.add_child(pine)
			pine.add_child(MeshFactory.cylinder(0.14, 3.4, Color("49352c"), Vector3.UP * 1.7))
			var green := Color("223c3b").lerp(rock, rng.randf_range(0.1, 0.52))
			pine.add_child(MeshFactory.loft([[1.38, 1.32, 1.4], [2.47, 0.69, 0.72], [2.49, 1.06, 1.12],
				[3.45, 0.51, 0.57], [3.5, 0.73, 0.8], [5.2, 0.04, 0.04]], green, Vector3.ZERO, Vector3.ZERO, 7))

## Worn plank promenade, with marram clumps at its ends and in the gaps between stores.
static func _promenade(hub: Node3D, wood: Color) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 74
	for i in 71:
		var p := Vector3(2.75 + i * 0.55, 0.022, 17.74 + rng.randf_range(-0.065, 0.065))
		hub.add_child(MeshFactory.box(Vector3(0.53, 0.063, 3.98), wood.lightened(rng.randf_range(0.01, 0.13)), p))
	for x: float in [3.2, 11.6, 12.9, 21.3, 22.6, 31.6, 33.1, 40.7]:
		var pos := Vector3(x, 0, rng.randf_range(20.1, 21.4))
		hub.add_child(MeshFactory.sphere(0.56, Color("535655"), pos, Vector3(1.7, 0.83, 1.3)))
		for j in 3:
			var clump := pos + Vector3(rng.randf_range(-0.97, 0.97), -0.06, rng.randf_range(-1.1, -0.4))
			for b in 5:
				var height := rng.randf_range(0.36, 0.94)
				hub.add_child(MeshFactory.loft([[0, 0.063, 0.055], [height * 0.7, 0.044, 0.03], [height, 0.003, 0.004, 0.09]],
					Color("797a48").lerp(Color("beb771"), rng.randf()), clump, Vector3(rng.randf_range(-0.42, 0.42), 0, (b - 2) * 0.32), 4))

## Break the silhouette with outcrops, distant headlands and a working harbour light.
static func _shoreline(root: Node3D, width: float) -> void:
	var rock := Color(0.19, 0.25, 0.29)
	var rng := RandomNumberGenerator.new()
	rng.seed = 498
	for side in [-5.0, width + 5.0]:
		for k in 12:
			var pos := Vector3(side, -0.6, -23 + k * 5)
			var scale := Vector3(5.2, rng.randf_range(2.5, 7.0), 5.0)
			root.add_child(MeshFactory.sphere(1.0, rock.lightened(0.03 * (k % 4)), pos, scale))
	for k in 19:
		var x := k * 23.0 - 18.0
		var z := rng.randf_range(-83.0, -47.0)
		for j in 3:
			var scale := Vector3(rng.randf_range(8, 17), rng.randf_range(3, 13), 9)
			root.add_child(MeshFactory.sphere(1.0, rock, Vector3(x + j * 5, -1.0, z + j * 2), scale))
	for k in 4:
		var island := Node3D.new()
		island.position = Vector3(-3 + k * 98, 0, -32 - k % 2 * 7)
		root.add_child(island)
		for j in 6:
			island.add_child(MeshFactory.sphere(1.0, rock, Vector3(-6 + j * 2.5, 0, j % 2), Vector3(4, 3.2 - absf(2.5 - j) * 0.7, 4)))
		for j in 5:
			var stripe := MeshFactory.cylinder(1.5 - j * 0.12, 1.7, Color("eee2c3") if j % 2 == 0 else Color("c34532"), Vector3(0, 3 + j * 1.6, 0))
			(stripe.mesh as CylinderMesh).top_radius -= 0.12
			island.add_child(stripe)
		island.add_child(MeshFactory.cylinder(1.35, 0.3, rock, Vector3(0, 10.2, 0)))
		var lens := MeshFactory.cylinder(0.75, 1.45, Color.WHITE, Vector3(0, 11, 0))
		lens.material_override = MeshFactory.material(Color.WHITE, 0.2, 0.0, Color(1.8, 0.94, 0.32))
		island.add_child(lens)
		var roof := MeshFactory.cylinder(1.18, 1.2, rock, Vector3(0, 12.3, 0))
		(roof.mesh as CylinderMesh).top_radius = 0.08
		island.add_child(roof)
		var flock := Node3D.new()
		island.add_child(flock)
		for j in 5:
			var gull := MeshFactory.gull()
			gull.scale *= 1.6
			gull.position = Vector3(12 + j, 8.0 + sin(j * 1.7) * 1.7, j * 2 - 6)
			flock.add_child(gull)
			_bob(gull, 0.55, 1.4 + j * 0.2)
		var orbit := flock.create_tween().set_loops()
		orbit.tween_property(flock, "rotation:y", TAU, 26.0).from(0.0)

static func _environment(root: Node3D, refs: Dictionary) -> void:
	var z := Catalog.zone(0)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = z.sky_top
	sky_mat.sky_horizon_color = z.sky_bottom
	sky_mat.ground_horizon_color = z.sky_bottom
	sky_mat.ground_bottom_color = z.water
	sky_mat.sun_angle_max = 5.0
	sky_mat.sky_curve = 0.32
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9d9ee")
	env.ambient_light_energy = z.ambient * 1.45
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = z.fog
	env.fog_density = 0.017
	env.fog_sky_affect = 0.24
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.045
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	refs["env"] = env
	refs["sky"] = sky_mat
	var sun := DirectionalLight3D.new()
	sun.light_color = z.light
	sun.light_energy = z.light_energy
	sun.rotation_degrees = Vector3(-12, 158, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 50.0
	root.add_child(sun)
	refs["sun"] = sun
	var sea := MeshFactory.box(Vector3(Catalog.ZONE_WIDTH * 12, 0.1, 300), z.water, Vector3(Catalog.ZONE_WIDTH * 4, -0.4, -164))
	sea.material_override = MeshFactory.material(z.water, 0.15, 0.2)
	root.add_child(sea)
	refs["sea"] = sea

## Blend the sky, fog and light toward the zone the player is standing in.
## night: 0 = the zone's normal dusk light, 1 = deep night (the day cycle darkens toward it).
static func blend_atmosphere(refs: Dictionary, x: float, dt: float, night := 0.0) -> void:
	var w := Catalog.ZONE_WIDTH
	var zf := clampf(x / w - 0.5, 0.0, float(Catalog.ZONES.size() - 1))
	var i0 := int(floor(zf))
	var i1 := mini(i0 + 1, Catalog.ZONES.size() - 1)
	# hold each zone's palette through its middle, cross-fade near the gates
	var t := smoothstep(0.35, 0.65, zf - float(i0))
	var a := Catalog.zone(i0)
	var b := Catalog.zone(i1)
	var k := clampf(dt * 2.0, 0.0, 1.0)
	var n := clampf(night, 0.0, 1.0)
	var dark := Color(0.02, 0.03, 0.07)
	var moon := Color(0.55, 0.62, 0.85)
	var env: Environment = refs.env
	var sky: ProceduralSkyMaterial = refs.sky
	var sun: DirectionalLight3D = refs.sun
	sky.sky_top_color = sky.sky_top_color.lerp((a.sky_top as Color).lerp(b.sky_top, t).lerp(dark, n), k)
	sky.sky_horizon_color = sky.sky_horizon_color.lerp((a.sky_bottom as Color).lerp(b.sky_bottom, t).lerp(Color(0.08, 0.09, 0.16), n), k)
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = sky.ground_bottom_color.lerp((a.water as Color).lerp(b.water, t), k)
	env.fog_light_color = env.fog_light_color.lerp((a.fog as Color).lerp(b.fog, t).lerp(Color(0.05, 0.06, 0.1), n), k)
	env.ambient_light_color = env.ambient_light_color.lerp(Color("c9d9ee").lerp(moon, n), k)
	env.ambient_light_energy = lerpf(env.ambient_light_energy, lerpf(float(a.ambient), float(b.ambient), t) * (1.45 - 0.7 * n), k)
	sun.rotation.x = deg_to_rad(-12.0 + n * 13.0)
	sun.light_color = sun.light_color.lerp((a.light as Color).lerp(b.light, t).lerp(moon, n), k)
	sun.light_energy = lerpf(sun.light_energy, lerpf(float(a.light_energy), float(b.light_energy), t) * (1.0 - 0.7 * n), k)

static func _wall(root: Node3D, pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = 1
	b.collision_mask = 0
	b.position = pos
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	root.add_child(b)
	return b

static func _solid(root: Node3D, pos: Vector3, size: Vector3, color: Color) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.add_child(MeshFactory.box(size, color))
	var b := StaticBody3D.new()
	b.collision_layer = 1
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	b.add_child(cs)
	n.add_child(b)
	root.add_child(n)
	return n

## Fit painted letters inside the timber, not a screen-facing billboard.
static func sign_text(text: String, color := Color("f6e6c4"), pos := Vector3.ZERO, rot_y := 0.0, width := 3.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UiKit.sign_font()
	l.font_size = UiKit.WORLD
	l.outline_size = 2
	l.modulate = color
	l.outline_modulate = Color("1f2627")
	l.double_sided = false
	var longest := 1.0
	for line in text.split("\n"):
		longest = maxf(longest, l.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x)
	l.pixel_size = minf(0.0075, width / longest)
	l.position = pos
	l.rotation.y = rot_y
	l.visibility_range_end = 42.0
	l.visibility_range_end_margin = 3.0
	return l

## Local -Z faces the customer. The lip and pins give the sign a readable edge in shadow.
## Shop name boards are cream with INK lettering; functional plates stay slate with cream.
static func _plaque(root: Node3D, pos: Vector3, title: String, width: float, height: float, trim: Color, lines := 1, light := false) -> Label3D:
	var face := UiKit.CREAM if light else Color("1c353b")
	var ink := UiKit.INK if light else Color("f7e6c1")
	root.add_child(MeshFactory.box(Vector3(width, height, 0.09), face, pos))
	for side: float in [-1, 1]:
		root.add_child(MeshFactory.box(Vector3(width + 0.055, 0.038, 0.12), trim, pos + Vector3(0, side * height * 0.48, 0)))
		root.add_child(MeshFactory.cylinder(0.026, 0.019, Color("cda466"), pos + Vector3(side * (width * 0.5 - 0.075), 0, -0.05), Vector3(PI * 0.5, 0, 0)))
	var label := sign_text(title, ink, pos + Vector3(0, 0, -0.052), PI, width - 0.34)
	label.pixel_size = minf(label.pixel_size, height * 0.58 / (UiKit.WORLD * lines))
	root.add_child(label)
	return label

## A two-line functional plate: small cream label over a large live count.
## Full reads SAND, never red (see CrewYard).
static func _plate2(root: Node3D, pos: Vector3, title: String, width: float, height: float, trim: Color) -> Label3D:
	_plaque(root, pos, "", width, height, trim, 2)
	var name := sign_text(title, Color("f7e6c1"), pos + Vector3(0, 0.17, -0.052), PI, width - 0.34)
	name.pixel_size = minf(name.pixel_size, 0.0035)
	root.add_child(name)
	var count := sign_text("0 / 0", Color("f7e6c1"), pos + Vector3(0, -0.10, -0.052), PI, width - 0.2)
	count.pixel_size = minf(count.pixel_size, 0.005)
	root.add_child(count)
	return count

static func board(root: Node3D, pos: Vector3, text: String, wood: Color, accent: Color, width := 2.4, rot_y := 0.0, height := 2.4) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = rot_y + PI
	for x in [-width * 0.43, width * 0.43]:
		n.add_child(MeshFactory.box(Vector3(0.125, height, 0.125), wood.darkened(0.25), Vector3(x, height * 0.5, 0)))
		n.add_child(MeshFactory.box(Vector3(0.138, 0.24, 0.138), accent.darkened(0.22), Vector3(x, 0.34, 0)))
	_plaque(n, Vector3(0, height - 0.2, -0.103), text, width, 0.62, accent)
	root.add_child(n)
	return n

static func lamp(root: Node3D, pos: Vector3, color: Color, energy := 2.6, rng := 7.0) -> OmniLight3D:
	var l := Node3D.new()
	l.position = pos
	root.add_child(l)
	l.add_child(MeshFactory.cylinder(0.015, 0.5, Color(0.15, 0.14, 0.13), Vector3(0, 0.25, 0)))
	l.add_child(MeshFactory.loft([[-0.065, 0.235, 0.235], [-0.035, 0.233, 0.233], [0.043, 0.09, 0.09], [0.12, 0.072, 0.072]], Color("29424a")))
	l.add_child(MeshFactory.cylinder(0.233, 0.016, Color("b9894f"), Vector3(0, -0.07, 0)))
	var bulb := MeshFactory.sphere(0.084, Color(1, 0.88, 0.6), Vector3(0, -0.1, 0))
	bulb.material_override = MeshFactory.material(Color(1, 0.9, 0.65), 0.2, 0.0, Color(1, 0.8, 0.45))
	l.add_child(bulb)
	var omni := OmniLight3D.new()
	omni.light_color = color
	omni.light_energy = energy
	omni.omni_range = rng
	omni.position = Vector3(0, -0.15, 0)
	l.add_child(omni)
	return omni

static func _zone(root: Node3D, i: int, refs: Dictionary) -> void:
	var z := Catalog.zone(i)
	var x0 := zone_x(i)
	var w := Catalog.ZONE_WIDTH
	var wood: Color = z.wood
	var zr := Node3D.new()
	zr.name = "Zone_%s" % z.id
	root.add_child(zr)
	var depth := DEPTH_MAX - DEPTH_MIN
	_solid(zr, Vector3(x0 + w * 0.5, -0.5, (DEPTH_MAX + DEPTH_MIN) * 0.5), Vector3(w, 1.0, depth), z.sand)
	# mudflat: darker wet ground, a sheet of shallow water, stones
	zr.add_child(MeshFactory.box(Vector3(w, 0.02, 14), (z.sand as Color).darkened(0.3), Vector3(x0 + w * 0.5, 0.005, -7)))
	var water := MeshFactory.box(Vector3(w, 0.04, 40), z.water, Vector3(x0 + w * 0.5, 0.03, -20.5))
	var wm := ShaderMaterial.new()
	wm.shader = preload("res://scripts/world/surf.gdshader")
	wm.set_shader_parameter("deep", z.water)
	wm.set_shader_parameter("foam", Color("98dbd6").lerp(z.accent, 0.22))
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.material_override = wm
	zr.add_child(water)
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + i
	for k in 10:
		var s := MeshFactory.sphere(rng.randf_range(0.2, 0.6), (z.sand as Color).darkened(0.45), Vector3(x0 + rng.randf_range(2, w - 2), 0.0, rng.randf_range(-12, -1)), Vector3(1.3, 0.5, 1.0))
		zr.add_child(s)
	# wooden posts marking the tideline, like an old pier
	for k in 7:
		var px := x0 + 3.0 + float(k) * (w - 6.0) / 6.0
		var height := rng.randf_range(0.95, 1.85)
		var post := Vector3(px, height, -11.5)
		zr.add_child(MeshFactory.cylinder(0.14, height + 0.2, wood.darkened(0.15), Vector3(px, height * 0.5 - 0.1, -11.5)))
		zr.add_child(MeshFactory.cylinder(0.155, 0.17, Color("d7b47a"), post - Vector3.UP * 0.23))
		if k == 1 or k == 4:
			var bird := MeshFactory.gull()
			bird.position = post + Vector3.UP * 0.2
			bird.rotation.y = 2.2
			bird.scale *= 1.35
			zr.add_child(bird)
		elif k % 2 == 0:
			zr.add_child(MeshFactory.box(Vector3(0.72, 0.36, 0.04), z.accent, post + Vector3(0.4, -0.22, 0), Vector3(0, -0.18, -0.08)))
	var bed := OysterBed.new()
	bed.setup(i, Vector2(w - 8.0, 8.0), 20)
	bed.position = Vector3(x0 + w * 0.5, 0, -6.5)
	zr.add_child(bed)
	refs.beds.append(bed)
	var bench_pos := Vector3(x0 + 14, 0, 6)
	_bench(zr, bench_pos, wood, z.accent, z.light)
	var bench := Station.new().setup("bench", i, 2.6, "Shuck Bench", Vector3(3, 2, 2))
	bench.position = bench_pos
	zr.add_child(bench)
	refs.stations.append(bench)
	var sell_pos := Vector3(x0 + 24, 0, 6)
	_sell_dock(zr, sell_pos, wood)
	var sell := Station.new().setup("sell", i, 1.9, "Sell Dock", Vector3(3.6, 0.3, 3.6))
	sell.position = sell_pos
	zr.add_child(sell)
	refs.stations.append(sell)
	board(zr, Vector3(x0 + 4.0, 0, 11.5), str(z.name).to_upper(), wood, z.accent, 3.6, PI)
	_crew_yard(zr, i, refs)
	_decor(zr, i)
	if i > 0:
		var gate := Node3D.new()
		gate.name = "Gate_%d" % i
		gate.position = Vector3(x0, 0, 8)
		for zz in range(-22, 24, 3):
			gate.add_child(MeshFactory.cylinder(0.14, 2.2, wood.darkened(0.2), Vector3(0, 1.1, float(zz))))
		gate.add_child(MeshFactory.box(Vector3(0.08, 0.08, depth), Color(0.6, 0.52, 0.38), Vector3(0, 1.8, 0)))
		gate.add_child(MeshFactory.box(Vector3(0.08, 0.08, depth), Color(0.6, 0.52, 0.38), Vector3(0, 1.1, 0)))
		var haze := MeshFactory.box(Vector3(0.3, 6, depth), z.fog, Vector3(0, 3, 0))
		var hm := MeshFactory.material(z.fog, 1.0)
		hm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hm.albedo_color = Color(z.fog.r, z.fog.g, z.fog.b, 0.45)
		haze.material_override = hm
		gate.add_child(haze)
		var body := StaticBody3D.new()
		body.collision_layer = 1
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(0.6, 9, depth)
		cs.shape = sh
		cs.position = Vector3(0, 4.5, 0)
		body.add_child(cs)
		gate.add_child(body)
		# toll board, facing back toward the zone you're coming from (-X)
		var toll := Node3D.new()
		toll.position = Vector3(-0.4, 0, -2)
		toll.rotation.y = -PI * 0.5
		gate.add_child(toll)
		toll.add_child(MeshFactory.box(Vector3(2.8, 1.2, 0.08), Color("24363b"), Vector3(0, 2.6, 0)))
		toll.add_child(sign_text("%s\n%s" % [str(z.name).to_upper(), Num.cash(float(z.gate))], (z.accent as Color).lightened(0.3), Vector3(0, 2.6, 0.05), 2.54))
		for side: float in [-1, 1]:
			toll.add_child(MeshFactory.box(Vector3(0.122, 3.22, 0.13), wood.darkened(0.2), Vector3(side * 1.15, 1.61, -0.102)))
		toll.add_child(MeshFactory.box(Vector3(0.09, 0.9, 0.09), wood, Vector3(0, 3.64, -0.12)))
		toll.add_child(MeshFactory.box(Vector3(0.09, 0.09, 0.6), wood, Vector3(0, 4.09, 0.12)))
		lamp(toll, Vector3(0, 3.6, 0.3), z.light, 2.0, 5.0)
		zr.add_child(gate)
		refs.gates[i] = gate
		var st := Station.new().setup("gate", i, 3.5, "Gate", Vector3(1.2, 9, 30))
		st.position = Vector3(x0, 0, 8)
		zr.add_child(st)
		refs.stations.append(st)

static func _boardwalk(root: Node3D, total_w: float) -> void:
	var count := int(total_w / 1.1)
	for k in count:
		var x := 0.6 + float(k) * 1.1
		var wood: Color = Catalog.zone(zone_at(x)).wood
		root.add_child(MeshFactory.box(Vector3(1.0, 0.08, 3.2), wood.lightened(0.05 * float(k % 3)), Vector3(x, 0.04, 2.0)))
	for k in int(total_w / 4.0):
		var x := 2.0 + float(k) * 4.0
		if is_equal_approx(fmod(x, Catalog.ZONE_WIDTH), 10.0):
			continue
		var wood: Color = Catalog.zone(zone_at(x)).wood
		root.add_child(MeshFactory.cylinder(0.08, 0.9, wood.darkened(0.3), Vector3(x, 0.45, 0.35)))
	# the rail has a gap on every beach (local x 30.6..33.8) where the crew go down to the flats (CrewYard.GAP_X)
	var rail := Color(0.55, 0.48, 0.36)
	for i in Catalog.ZONES.size():
		var x0 := zone_x(i)
		for span in [Vector2(0, 7.8), Vector2(12.2, 30.6), Vector2(33.8, Catalog.ZONE_WIDTH)]:
			root.add_child(MeshFactory.box(Vector3(span.y - span.x, 0.05, 0.05), rail, Vector3(x0 + (span.x + span.y) * 0.5, 0.85, 0.35)))
		for gx in [7.8, 12.2, 30.6, 33.8]:
			root.add_child(MeshFactory.cylinder(0.11, 1.1, Color(0.3, 0.22, 0.15), Vector3(x0 + gx, 0.55, 0.35)))

static func _bench(root: Node3D, pos: Vector3, wood: Color, accent: Color, light: Color) -> void:
	var n := _solid(root, pos + Vector3(0, 0.5, 0.6), Vector3(3.0, 1.0, 1.0), wood.darkened(0.2))
	n.add_child(MeshFactory.box(Vector3(3.1, 0.09, 1.1), wood.lightened(0.12), Vector3(0, 0.54, 0)))
	# A dark cutting mat and brass corners frame the impact without another HUD panel.
	var mat := Color("254649")
	n.add_child(MeshFactory.box(Vector3(1.04, 0.028, 0.76), mat, Vector3(0.12, 0.605, -0.12)))
	for x in [-0.35, 0.59]:
		for z in [-0.445, 0.205]:
			n.add_child(MeshFactory.cylinder(0.023, 0.012, Color("d69c59"), Vector3(x, 0.62, z)))
	var shell := MeshFactory.oyster(Color("7d8792"), Color("dfad77"), false, Vector3(0.48, 0.62, 0.45))
	shell.position = Vector3(0.12, 0.61, -0.12)
	shell.rotation.y = 0.64
	n.add_child(shell)
	for j in 9:
		var plank := wood.darkened(0.26 + 0.045 * (j % 3))
		n.add_child(MeshFactory.box(Vector3(0.32, 0.88, 0.035), plank, Vector3((j - 4) * 0.33, 0, -0.51)))
	n.add_child(MeshFactory.box(Vector3(3.02, 0.075, 0.055), mat, Vector3(0, 0.42, -0.54)))
	var k := MeshFactory.knife(Color(0.8, 0.82, 0.84))
	k.position = Vector3(0.9, 0.6, 0)
	n.add_child(k)
	for j in 6:
		var s := MeshFactory.shell(0.2, 0.26, 0.07, Color(0.58, 0.58, 0.55))
		s.position = Vector3(-1.26 + j * 0.125, 0.6, (j % 3) * 0.12 - 0.12)
		s.rotation.y = j * 0.9
		n.add_child(s)
	n.add_child(MeshFactory.cylinder(0.16, 0.26, Color(0.55, 0.57, 0.58), Vector3(1.25, 0.68, 0.2)))
	for x in [-1.6, 1.6]:
		root.add_child(MeshFactory.box(Vector3(0.14, 2.8, 0.14), wood.darkened(0.25), pos + Vector3(x, 1.4, 1.35)))
	root.add_child(MeshFactory.box(Vector3(3.6, 0.1, 1.8), wood.darkened(0.1), pos + Vector3(0, 2.85, 0.75), Vector3(0.18, 0, 0)))
	for j in 7:
		var board_color := wood.darkened(0.37 + 0.045 * (j % 3))
		root.add_child(MeshFactory.box(Vector3(3.28, 0.298, 0.085), board_color, pos + Vector3(0, 0.68 + j * 0.31, 1.4)))
	for side in [-1, 1]:
		root.add_child(MeshFactory.box(Vector3(0.12, 1.92, 0.08), wood.darkened(0.23), pos + Vector3(side * 1.38, 1.72, 1.31)))
		# Painted cork floats on short cords.
		var y: float = 1.77 + 0.11 * side
		var x: float = 1.1 * side
		root.add_child(MeshFactory.cylinder(0.011, 2.66 - y, Color("c2996c"), pos + Vector3(x, (2.66 + y) * 0.5, 1.16)))
		root.add_child(MeshFactory.sphere(0.125, Color("c45632") if side > 0 else mat, pos + Vector3(x, y, 1.16), Vector3(1, 1.57, 1)))
		root.add_child(MeshFactory.cylinder(0.128, 0.062, Color("eddbb6"), pos + Vector3(x, y, 1.16)))
	_plaque(root, pos + Vector3(0, 2.373, 1.278), "SHUCK", 1.74, 0.449, accent)
	lamp(root, pos + Vector3(0.86, 2.46, 0.4), light, 1.26, 5.5)

static func _sell_dock(root: Node3D, pos: Vector3, wood: Color) -> void:
	for k in 5:
		root.add_child(MeshFactory.box(Vector3(3.6, 0.12, 0.66), wood.lightened(0.04 * float(k % 2)), pos + Vector3(0, 0.08, -1.4 + k * 0.7)))
	for x in [-1.7, 1.7]:
		for zz in [-1.6, 1.6]:
			root.add_child(MeshFactory.cylinder(0.1, 1.0, wood.darkened(0.3), pos + Vector3(x, 0.5, zz)))
	var crate := MeshFactory.crate(Vector3(0.6, 0.5, 0.6), wood.lightened(0.1))
	crate.position = pos + Vector3(-1.3, 0.4, -1.2)
	root.add_child(crate)
	root.add_child(MeshFactory.box(Vector3(0.1, 1.6, 0.1), Color(0.3, 0.3, 0.32), pos + Vector3(1.3, 0.9, -1.3)))
	root.add_child(MeshFactory.cylinder(0.3, 0.04, Color(0.6, 0.6, 0.6), pos + Vector3(1.3, 1.5, -1.0)))
	board(root, pos + Vector3(0, 0, -1.9), "SELL", wood, Color(0.45, 0.85, 0.55), 1.8)
	root.add_child(MeshFactory.box(Vector3(0.09, 1.09, 0.09), wood, pos + Vector3(0, 2.77, -1.976)))
	root.add_child(MeshFactory.box(Vector3(0.09, 0.09, 0.66), wood, pos + Vector3(0, 3.3, -1.74)))
	lamp(root, pos + Vector3(0, 2.8, -1.5), Color(1, 0.85, 0.6), 2.0, 5.0)

static func _decor(root: Node3D, i: int) -> void:
	var z := Catalog.zone(i)
	var x0 := zone_x(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + i
	for k in 10:
		var p := Vector3(x0 + rng.randf_range(3, Catalog.ZONE_WIDTH - 3), 0, rng.randf_range(14, 29))
		if i == 0 and p.z < 25.0:
			p.z = rng.randf_range(25.0, 29.0)
		elif p.x - x0 > 29.0 and p.z < 17.0:
			p.z = rng.randf_range(17.0, 29.0)   # keep the crew outpost clear
		match i:
			0, 7:
				if k % 2 == 0:
					var c := MeshFactory.crate(Vector3(0.6, 0.55, 0.6), (z.wood as Color).lightened(0.05))
					c.position = p + Vector3(0, 0.28, 0)
					c.rotation.y = rng.randf() * PI
					root.add_child(c)
				else:
					root.add_child(MeshFactory.sphere(1.2, (z.wood as Color).darkened(0.1), p + Vector3(0, 0.1, 0), Vector3(1.0, 0.35, 2.2)))
			1:
				root.add_child(MeshFactory.sphere(rng.randf_range(0.8, 1.8), Color(0.32, 0.31, 0.3), p, Vector3(1.3, 0.7, 1.0)))
			2:
				for s in 4:
					root.add_child(MeshFactory.box(Vector3(0.22, 1.3, 0.1), Color(0.22, 0.36, 0.22).lightened(s * 0.04), p + Vector3(0, 0.65 + s * 1.2, 0), Vector3(0, 0, sin(s) * 0.2)))
			3:
				for s in 3:
					root.add_child(MeshFactory.cylinder(0.12, rng.randf_range(0.8, 2.0), (z.accent as Color).darkened(0.3), p + Vector3(s * 0.3 - 0.3, 0.6, 0), Vector3(0, 0, (s - 1) * 0.35)))
			4:
				root.add_child(MeshFactory.cylinder(0.08, rng.randf_range(1.5, 3), (z.accent as Color).darkened(0.4), p + Vector3(0, 1, 0)))
				var glow := MeshFactory.sphere(0.12, z.accent, p + Vector3(0, 2.2, 0))
				glow.material_override = MeshFactory.material(z.accent, 0.3, 0.0, (z.accent as Color) * 0.8)
				root.add_child(glow)
			5:
				root.add_child(MeshFactory.sphere(rng.randf_range(0.8, 1.6), Color(0.12, 0.08, 0.08), p, Vector3(1.2, 0.8, 1.0)))
				var ember := MeshFactory.sphere(0.25, Color(1, 0.4, 0.15), p + Vector3(0, 0.6, 0))
				ember.material_override = MeshFactory.material(Color(1, 0.4, 0.15), 0.3, 0.0, Color(1, 0.3, 0.05))
				root.add_child(ember)
			6:
				root.add_child(MeshFactory.box(Vector3(0.5, rng.randf_range(3, 7), 0.5), Color(0.08, 0.08, 0.1), p + Vector3(0, 2, 0), Vector3(0, rng.randf() * PI, rng.randf_range(-0.2, 0.2))))
	# street lamps along the boardwalk
	var wood: Color = z.wood
	for k in 3:
		var lx := x0 + 4.5 + float(k) * 15.0
		root.add_child(MeshFactory.box(Vector3(0.132, 3.74, 0.132), Color("43372f"), Vector3(lx, 1.87, 4.0)))
		root.add_child(MeshFactory.box(Vector3(0.11, 0.11, 1.09), wood, Vector3(lx, 3.67, 3.68)))
		root.add_child(MeshFactory.box(Vector3(0.072, 0.84, 0.072), wood, Vector3(lx, 3.34, 3.72), Vector3(-0.73, 0, 0)))
		lamp(root, Vector3(lx, 3.17, 3.26), z.light, 1.6 if i < 6 else 2.4, 8.0)

# ------------------------------------------------------------------ HQ
static func _hub(root: Node3D, refs: Dictionary) -> void:
	var hub := Node3D.new()
	hub.name = "HQ"
	root.add_child(hub)
	var z := Catalog.zone(0)
	var wood: Color = z.wood
	_promenade(hub, wood)
	_booth(hub, refs, "shop", Vector3(7, 0, 19), "TACKLE & TOOLS", wood, Color(0.35, 0.55, 0.62), "Upgrade Shop")
	_booth(hub, refs, "crew", Vector3(17, 0, 20), "HIRING HALL", wood, z.accent, "Crew HQ: hire workers and robots")
	_booth(hub, refs, "pets", Vector3(27, 0, 20), "CLAM HATCHERY", wood, Color("b98286"), "Pet Clams: hatch pets with pearls")
	_booth(hub, refs, "reshell", Vector3(37, 0, 19), "PEARL MERCHANT", wood, Color(0.95, 0.8, 0.4), "Golden Shells: permanent sales bonus")
	# Old Gus's table: gamble today's haul (dice, War)
	var gt := GambleTable.new()
	gt.position = Vector3(21.5, 0, 13.0)
	hub.add_child(gt)
	refs["gamble"] = gt
	var gst := Station.new().setup("gamble", 0, 2.3, "Old Gus: games of chance", Vector3(2.2, 1.6, 1.6))
	gst.position = gt.position
	gst.collision_layer = 0
	Counter.stock_table(gt, refs)
	hub.add_child(gst)
	refs.stations.append(gst)
	# the Muddy Shallows crew outpost is built by _crew_yard like every other beach

## Every beach has a crew outpost behind the boardwalk: Dock Bin, crew shuck bench, Meat Crate
## and a market cart. Layout is the same on each beach, offset by the zone's x (CrewYard uses it).
static func _crew_yard(root: Node3D, i: int, refs: Dictionary) -> void:
	var z := Catalog.zone(i)
	var wood: Color = z.wood
	var x0 := zone_x(i)
	var bin_pos := Vector3(x0 + 33, 0, 8)
	var bin := MeshFactory.crate(Vector3(2.2, 1.2, 1.8), Color(0.24, 0.3, 0.32))
	bin.position = bin_pos + Vector3(0, 0.6, 0)
	root.add_child(bin)
	var crate_pos := Vector3(x0 + 39, 0, 8)
	var cr := MeshFactory.crate(Vector3(2.2, 1.2, 1.8), wood.lightened(0.1))
	cr.position = crate_pos + Vector3(0, 0.6, 0)
	root.add_child(cr)
	# Reserve the second line for the live inventory counts from CrewYard.
	var bin_lbl := _plate2(root, bin_pos + Vector3(0, 0.62, -0.934), "DOCK BIN", 1.69, 0.65, Color("82a8aa"))
	var crate_lbl := _plate2(root, crate_pos + Vector3(0, 0.62, -0.934), "MEAT CRATE", 1.69, 0.65, Color("ba764e"))
	var bin_st := Station.new().setup("bin", i, 2.5, "Dock Bin", Vector3(2.4, 1.6, 2.0))
	bin_st.position = bin_pos
	root.add_child(bin_st)
	refs.stations.append(bin_st)
	var bench := Vector3(x0 + 36, 0, 12)
	var market := Vector3(x0 + 41, 0, 14)
	_solid(root, Vector3(x0 + 36, 0.5, 12.6), Vector3(4, 1, 1), wood.darkened(0.15))
	root.add_child(MeshFactory.box(Vector3(4.1, 0.08, 1.1), wood.lightened(0.1), Vector3(x0 + 36, 1.04, 12.6)))
	_market_cart(root, market, wood)
	for x in [34.1, 37.9]:
		root.add_child(MeshFactory.box(Vector3(0.104, 3.29, 0.104), wood, Vector3(x0 + x, 1.645, 12.71)))
	root.add_child(MeshFactory.box(Vector3(4.46, 0.121, 1.82), Color("31515b"), Vector3(x0 + 36, 3.32, 12.45), Vector3(-0.12, 0, 0)))
	lamp(root, Vector3(x0 + 36, 2.8, 12.4), z.light, 2.2, 7.0)
	refs.yards.append({"bin_pos": bin_pos, "crate_pos": crate_pos, "crew_bench": bench, "market": market,
		"bin_label": bin_lbl, "crate_label": crate_lbl})

## The handcart coordinators load meat crates onto.
static func _market_cart(root: Node3D, pos: Vector3, wood: Color) -> void:
	root.add_child(MeshFactory.box(Vector3(1.4, 0.12, 1.0), wood.lightened(0.05), pos + Vector3(0, 0.55, 0)))
	for x in [-0.66, 0.66]:
		root.add_child(MeshFactory.box(Vector3(0.06, 0.35, 1.0), wood.darkened(0.1), pos + Vector3(x, 0.78, 0)))
	for z in [-0.45, 0.45]:
		root.add_child(MeshFactory.cylinder(0.32, 0.08, Color(0.2, 0.16, 0.12), pos + Vector3(0.1, 0.32, z * 1.2), Vector3(PI * 0.5, 0, 0)))
	root.add_child(MeshFactory.cylinder(0.03, 1.3, wood.darkened(0.2), pos + Vector3(1.15, 0.75, 0), Vector3(0, 0, 1.2)))
	for k in 3:
		var c := MeshFactory.crate(Vector3(0.5, 0.38, 0.45), Color(0.6, 0.35, 0.3))
		c.position = pos + Vector3(-0.3 + float(k % 2) * 0.55, 0.82 + float(k / 2) * 0.4, 0.05)
		root.add_child(c)
	for side: float in [-1, 1]:
		root.add_child(MeshFactory.box(Vector3(0.052, 1.28, 0.052), wood, pos + Vector3(0.58 * side, 1.22, 0.32)))
	_plaque(root, pos + Vector3(0, 1.82, 0.26), "MARKET", 1.42, 0.38, wood)

static func _booth(root: Node3D, refs: Dictionary, kind: String, pos: Vector3, title: String, wood: Color, accent: Color, tip: String) -> void:
	var hut := Node3D.new()
	hut.position = pos
	root.add_child(hut)
	var paint := accent.lerp(Color("183641"), 0.48)
	var cream := Color("e2c69b")
	var beams := wood.darkened(0.36)
	var roof: Color = {"shop": Color("375665"), "crew": Color("914839"), "pets": Color("406359"), "reshell": Color("4c485d")}[kind]
	var pitch := 0.38 if kind in ["crew", "reshell"] else 0.265
	var ridge := 3.15 + 2.34 * tan(pitch)
	# The ridge runs inland. Side panels and the projecting eaves read from the boardwalk.
	_solid(hut, Vector3(0, 0.55, 0.9), Vector3(3.6, 1.1, 1.0), beams)
	_solid(hut, Vector3(0, 1.6, 2.6), Vector3(4.2, 3.2, 0.2), beams)
	hut.add_child(MeshFactory.box(Vector3(4.32, 0.12, 3.14), wood, Vector3(0, 0.06, 1.22)))
	for j in 13:
		var shade := paint.lightened(0.022 * (j * 5 % 4))
		hut.add_child(MeshFactory.box(Vector3(0.267, 0.96, 0.057), shade, Vector3((j - 6) * 0.276, 0.59, 0.378)))
	for y in [0.18, 1.01]:
		hut.add_child(MeshFactory.box(Vector3(3.67, 0.076, 0.087), beams, Vector3(0, y, 0.336)))
	hut.add_child(MeshFactory.box(Vector3(3.88, 0.117, 1.23), wood.lightened(0.15), Vector3(0, 1.13, 0.88)))
	for side: float in [-1, 1]:
		hut.add_child(MeshFactory.box(Vector3(0.16, 3.24, 0.16), beams, Vector3(1.97 * side, 1.62, 0.35)))
		hut.add_child(MeshFactory.box(Vector3(0.2, 0.58, 0.21), paint, Vector3(1.97 * side, 0.39, 0.35)))
		for j in 10:
			hut.add_child(MeshFactory.box(Vector3(0.12, 0.31, 2.34), paint.lightened(0.018 * (j % 3)), Vector3(side * 2.0, 0.27 + j * 0.31, 1.49), Vector3(0, 0, -side * 0.08)))
		var angle := Vector3(0, 0, -side * pitch)
		var span := 2.38 / cos(pitch)
		hut.add_child(MeshFactory.box(Vector3(span, 0.14, 3.88), roof, Vector3(side * 1.18, (3.15 + ridge) * 0.5, 1.17), angle))
		hut.add_child(MeshFactory.box(Vector3(span, 0.15, 0.12), cream, Vector3(side * 1.18, (3.15 + ridge) * 0.5, -0.78), angle))
		for rib in 4:
			hut.add_child(MeshFactory.box(Vector3(span, 0.18, 0.048), roof.lightened(0.1), Vector3(side * 1.18, (3.15 + ridge) * 0.5, -0.6 + rib * 1.14), angle))
		hut.add_child(MeshFactory.box(Vector3(0.12, 0.99, 0.12), beams, Vector3(side * 1.65, 2.44, 0.34), Vector3(0, 0, side * 0.77)))
		# Shutter panels, folded open.
		hut.add_child(MeshFactory.box(Vector3(0.45, 1.52, 0.087), paint, Vector3(side * 1.63, 1.95, 0.34)))
		for j in 6:
			hut.add_child(MeshFactory.box(Vector3(0.384, 0.095, 0.055), paint.lightened(0.08), Vector3(side * 1.63, 1.39 + j * 0.218, 0.291), Vector3(0.32, 0, 0)))
	# Graduated gable boards close the triangular end of the roof.
	for j in 8:
		var rise := (ridge - 3.15) / 8.0
		hut.add_child(MeshFactory.box(Vector3(4.62 * (1.0 - j / 8.0), rise + 0.006, 0.12), paint.lightened(0.016 * (j % 3)), Vector3(0, 3.15 + (j + 0.5) * rise, -0.58)))
	hut.add_child(MeshFactory.box(Vector3(4.43, 0.44, 0.19), beams, Vector3(0, 2.99, -0.57)))
	_plaque(hut, Vector3(0, 3.055, -0.723), title, 3.81, 0.563, cream, 1, true)
	# the hatchery awning is dusty rose and cream, not bubblegum: muted coral / pale straw
	var stripe_a := Color("c08474") if kind == "pets" else accent.darkened(0.15)
	var stripe_b := Color("d6c6b4") if kind == "pets" else cream
	for j in 13:
		var fabric := stripe_a if j % 2 == 0 else stripe_b
		hut.add_child(MeshFactory.box(Vector3(0.321, 0.055, 0.86), fabric, Vector3((j - 6) * 0.32, 2.723, -0.38), Vector3(-0.18, 0, 0)))
		hut.add_child(MeshFactory.box(Vector3(0.32, 0.165, 0.052), fabric, Vector3((j - 6) * 0.32, 2.58, -0.8)))
	hut.add_child(MeshFactory.box(Vector3(3.74, 0.085, 0.42), wood, Vector3(0, 1.57, 2.29)))
	for i in 4:
		var bottle := MeshFactory.loft([[0, 0.078, 0.078], [0.23, 0.078, 0.078], [0.27, 0.039, 0.039], [0.36, 0.039, 0.039]], paint.lightened(0.07 * i), Vector3(-1.22 + i * 0.216, 1.62, 2.26), Vector3.ZERO, 8)
		hut.add_child(bottle)
	# A weather pennant on the hall, a stovepipe over the tool shop.
	if kind in ["crew", "shop"]:
		var height := 1.9 if kind == "crew" else 1.26
		var rad := 0.038 if kind == "crew" else 0.139
		hut.add_child(MeshFactory.cylinder(rad, height, beams, Vector3(1.2, ridge - 0.38 + height * 0.49, 2.12)))
		if kind == "crew":
			hut.add_child(MeshFactory.box(Vector3(0.88, 0.397, 0.032), roof.lightened(0.11), Vector3(1.63, ridge + 1.22, 2.12), Vector3(0, -0.13, -0.085)))
		else:
			hut.add_child(MeshFactory.cylinder(0.194, 0.087, roof, Vector3(1.2, ridge + 0.85, 2.12)))
	if kind == "crew":
		var clerk := Figures.person("coordinator", 1)
		clerk.position = Vector3(-0.9, 0.23, 1.9)
		hut.add_child(clerk)
	# the goods on the counter: look at one to read its tag, click to buy (at dawn)
	Counter.stock(hut, kind, refs)
	lamp(hut, Vector3(0.85, 2.65, 1.43), Color(1, 0.82, 0.55), 1.35, 4.3)
	var st := Station.new().setup(kind, 0, 2.6, tip, Vector3(4, 3, 3))
	st.collision_layer = 0          # the counter items are what you point at
	st.position = pos
	root.add_child(st)
	refs.stations.append(st)

## Gentle forever-bob + spin so landmarks feel alive. Node must already be in the tree.
static func _bob(n: Node3D, amp: float, period: float) -> void:
	if not n.is_inside_tree():
		return
	var y := n.position.y
	var tw := n.create_tween().set_loops()
	tw.tween_property(n, "position:y", y + amp, period * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(n, "position:y", y, period * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var spin := n.create_tween().set_loops()
	spin.tween_property(n, "rotation:y", TAU, period * 3.0).from(0.0)
