extends Node
class_name HandsView
## First-person hands in their own SubViewport world with their own camera, so they never
## clip into the world. Right hand holds the rake (on the beach) or the knife (at a bench);
## the left hand holds the oyster you're working on. Spring sway + swing/stab animations.

enum Tool { RAKE, KNIFE }

var main_camera: Camera3D
var viewport: SubViewport
var cam: Camera3D
var sway_root: Node3D
var display: TextureRect
var layer: CanvasLayer
var held_slot: Node3D
var left_hand: Node3D
var right_hand: Node3D
var right_rest_pos := Vector3(0.30, -0.29, -0.54)
var right_rest_rot := Vector3(0.3, 1.32, -0.12)
var left_rest_pos := Vector3(-0.285, -0.285, -0.52)
var tool_node: Node3D
var tool := -1
var held_model: Node3D
var held_zone := -2
var held_open := false

var sway := Vector3.ZERO
var sway_vel := Vector3.ZERO
var omega := 18.0
var zeta := 0.52
var swing := 0.0
var stab := 0.0
var bob_t := 0.0
# shucking: each stab picks a style (jab, twist-and-pry, wiggle); the held oyster jolts and its
# lid creeps open with progress; a gold glint light flashes on a PERFECT.
var stab_style := 0
var stab_power := 1.0
var jolt := 0.0
var glint := 0.0
var glint_light: OmniLight3D
var aim_v := 0.5
var aim_hot := false
var aim_on := false
var shuck_k := 0.0
var lid_open := 0.0
var t := 0.0
var bucket: Node3D
var left_grip: Node3D
const BUCKET_SCALE := 0.5
const CARRY_POS := Vector3(-0.2, -0.15, -0.64)
var bucket_fill: Node3D
var bucket_on := true
var bucket_count := 0
var bucket_bump := 0.0
var bucket_yaw := 0.0

func setup(main_cam: Camera3D) -> void:
	main_camera = main_cam
	layer = CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	display = TextureRect.new()
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.stretch_mode = TextureRect.STRETCH_SCALE
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(display)

	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	Settings.changed.connect(_apply_video)
	_apply_video()
	add_child(viewport)
	display.texture = viewport.get_texture()

	cam = Camera3D.new()
	cam.fov = main_camera.fov
	cam.near = 0.01
	cam.far = 12.0
	viewport.add_child(cam)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.8)
	env.ambient_light_energy = 0.38
	var we := WorldEnvironment.new()
	we.environment = env
	viewport.add_child(we)

	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.9, 0.75)
	key.light_energy = 0.9
	key.rotation_degrees = Vector3(-35, -30, 0)
	viewport.add_child(key)
	var fill := OmniLight3D.new()
	fill.light_color = Color(0.6, 0.75, 1.0)
	fill.light_energy = 0.35
	fill.position = Vector3(-0.4, 0.2, -0.6)
	fill.omni_range = 3.0
	viewport.add_child(fill)

	sway_root = Node3D.new()
	cam.add_child(sway_root)

	left_hand = MeshFactory.hand(false)
	left_hand.position = left_rest_pos
	left_hand.rotation = Vector3(0.18, -0.21, -0.28)
	left_hand.scale = Vector3(0.68, 0.68, 0.68)
	sway_root.add_child(left_hand)
	# a closed fist for the bucket handle, swapped in for the cupped hand
	left_grip = MeshFactory.hand(true)
	left_grip.scale = Vector3(-0.68, 0.68, 0.68)
	left_grip.visible = false
	sway_root.add_child(left_grip)
	_build_bucket()

	right_hand = MeshFactory.hand(true)
	right_hand.position = right_rest_pos
	right_hand.rotation = right_rest_rot
	right_hand.scale = Vector3(0.68, 0.68, 0.68)
	sway_root.add_child(right_hand)

	held_slot = Node3D.new()
	held_slot.position = Vector3(-0.32, -0.22, -0.50)
	held_slot.rotation = Vector3(0.55, 0.22, -0.12)
	sway_root.add_child(held_slot)

	glint_light = OmniLight3D.new()
	glint_light.light_color = Color(1.0, 0.82, 0.4)
	glint_light.light_energy = 0.0
	glint_light.omni_range = 1.2
	glint_light.position = Vector3(-0.2, -0.12, -0.55)
	sway_root.add_child(glint_light)

	set_tool(Tool.RAKE)
	resize()
	get_window().size_changed.connect(resize)

func _apply_video() -> void:
	viewport.msaa_3d = Viewport.MSAA_2X if Settings.antialiasing else Viewport.MSAA_DISABLED
	viewport.scaling_3d_scale = Settings.render_scale

func resize() -> void:
	var s: Vector2i = get_window().size
	if s.x < 2:
		s = Vector2i(1920, 1080)
	viewport.size = s

func set_tool(t: int) -> void:
	if t == tool:
		return
	tool = t
	if tool_node != null:
		tool_node.queue_free()
	if t == Tool.KNIFE:
		tool_node = MeshFactory.knife(Color(0.78, 0.8, 0.82))
		# handle through the fist, blade forward along the hand's X axis
		tool_node.position = MeshFactory.GRIP + Vector3(0.03, 0, 0)
		tool_node.rotation = Vector3(0, -PI * 0.5, 0)
	else:
		tool_node = Node3D.new()
		var shaft := MeshFactory.cylinder(0.022, 1.06, Color(0.42, 0.3, 0.2), Vector3(0, 0.0, -0.37), Vector3(PI * 0.5, 0, 0))
		tool_node.add_child(shaft)
		for i in 3:
			tool_node.add_child(MeshFactory.cylinder(0.026, 0.024, Color("d99e54"), Vector3(0, 0, -0.64 - i * 0.043), Vector3(PI * 0.5, 0, 0)))
		tool_node.add_child(MeshFactory.box(Vector3(0.385, 0.037, 0.052), Color("425461"), Vector3(0, 0, -0.9)))
		for side: float in [-1, 1]:
			tool_node.add_child(MeshFactory.cylinder(0.009, 0.216, Color("9e7950"), Vector3(side * 0.074, 0, -0.823), Vector3(PI * 0.5, -side * 0.766, 0)))
		for i in 6:
			var tine := MeshFactory.loft([[-0.125, 0.006, 0.01, 0.046], [-0.082, 0.012, 0.015, 0.012],
				[-0.01, 0.014, 0.019]], Color("93a5a6"), Vector3(-0.16 + i * 0.064, 0, -0.9), Vector3.ZERO, 6)
			tool_node.add_child(tine)
		# the shaft runs through the curled fingers, out along the hand's X axis
		tool_node.position = MeshFactory.GRIP
		tool_node.rotation = Vector3(0, -PI * 0.5, 0)
	right_hand.add_child(tool_node)

## zone -1 = empty hand.
func show_oyster(zone_i: int, open: bool) -> void:
	if zone_i == held_zone and open == held_open:
		return
	held_zone = zone_i
	held_open = open
	lid_open = 0.0
	if held_model != null:
		held_model.queue_free()
		held_model = null
	if zone_i < 0:
		return
	var z := Catalog.zone(zone_i)
	held_model = MeshFactory.oyster(z.shell, z.meat, open)
	held_model.scale = Vector3.ONE * 0.111
	held_slot.add_child(held_model)
	if open:
		var lid := held_model.get_node("Lid") as Node3D
		lid.rotation.x = -0.36
		var snap := lid.create_tween()
		snap.tween_property(lid, "rotation:x", -1.98, 0.115).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func do_swing() -> void:
	swing = 1.0

## perfect = bigger, faster, gold-glinting stab. Styles rotate so a long shuck doesn't look canned.
func do_stab(perfect := false) -> void:
	stab = 1.0
	stab_style = (stab_style + 1 + (1 if perfect else 0)) % 3
	stab_power = 1.35 if perfect else 1.0
	jolt = 1.0 if perfect else 0.6
	if perfect:
		glint = 1.0

## The knife tip drifts with the timing meter while you hold it at the bench (hot = in the gold band).
func aim(v: float, hot: bool, on: bool) -> void:
	aim_v = v
	aim_hot = hot
	aim_on = on

## 0..1 shuck progress: the held oyster's lid creeps open as you work the hinge.
func set_shuck_progress(k: float) -> void:
	shuck_k = k

func sync(delta_rot: Vector2, move: Vector3, dt: float, bob_amount: float) -> void:
	if main_camera == null or cam == null:
		return
	cam.global_transform = main_camera.global_transform
	cam.fov = main_camera.fov
	var target := Vector3(
		clampf(delta_rot.y * 2.2, -0.06, 0.06) + clampf(-move.x * 0.012, -0.03, 0.03),
		clampf(-delta_rot.x * 2.2, -0.06, 0.06) + clampf(move.y * 0.004, -0.02, 0.02),
		0.0)
	var acc := (target - sway) * omega * omega - sway_vel * (2.0 * zeta * omega)
	sway_vel += acc * dt
	sway += sway_vel * dt
	sway = sway.limit_length(0.09)
	bob_t += dt * 9.0 * bob_amount
	var bob := Vector3(sin(bob_t) * 0.012, absf(cos(bob_t)) * 0.014, 0) * bob_amount
	sway_root.position = sway + bob
	sway_root.rotation = Vector3(sway.y * 2.5, sway.x * 2.5, sway.x * 1.5)
	held_slot.position = Vector3(-0.269 - sway.x * 0.5, -0.233 - sway.y * 0.4, -0.565)
	held_slot.rotation = Vector3(0.55 + sway.y, 0.22 + sway.x, -0.12 + sway.x * 2.0)
	# rake: lift then chop down and forward
	if swing > 0.0:
		swing = maxf(0.0, swing - dt * 5.5)
		var k := sin(swing * PI)
		right_hand.position = right_rest_pos + Vector3(-0.05 * k, 0.12 * k, -0.08 * k)
		# the shaft lifts, then chops down through the fist
		right_hand.rotation = right_rest_rot + Vector3(0, 0, 0.75 * k - 0.6 * (1.0 - swing) * k)
	# knife: three stab styles toward the oyster's hinge
	elif stab > 0.0:
		stab = maxf(0.0, stab - dt * (7.0 if stab_power <= 1.0 else 6.0))
		var p := 1.0 - stab                       # 0 → 1 over the stab
		var s := sin(stab * PI) * stab_power
		var jab := Vector3(-0.22 * s, 0.06 * s, -0.06 * s)
		var rot := Vector3(-0.2 * s, 0.5 * s, 0)
		match stab_style:
			1:  # twist and pry: drive in, then lever the hinge
				var lever := smoothstep(0.35, 0.8, p) * (1.0 - smoothstep(0.85, 1.0, p))
				jab += Vector3(0.02, 0.05 * lever, 0)
				rot += Vector3(0.55 * lever, 0, -0.9 * lever)
			2:  # wiggle the blade in the gap
				var w := sin(p * PI * 5.0) * sin(stab * PI)
				jab += Vector3(0.012 * w, 0, 0)
				rot += Vector3(0, 0.28 * w, 0.2 * w)
		right_hand.position = right_rest_pos + jab
		right_hand.rotation = right_rest_rot + rot
		left_hand.position = left_rest_pos + Vector3(0.01 * s, -0.012 * s, 0)
	else:
		var rest_pos := right_rest_pos
		var rest_rot := right_rest_rot
		if aim_on:
			# hover the knife over the hinge, drifting with the meter; steady and raised in the gold band
			var off := (aim_v - 0.5) * 2.0
			rest_pos += Vector3(-0.06 + off * 0.035, 0.03 + (0.015 if aim_hot else 0.0), -0.02)
			rest_rot += Vector3(-0.08, 0.2 + off * 0.12, off * 0.1 + sin(t * 9.0) * (0.0 if aim_hot else 0.02))
		right_hand.position = right_hand.position.lerp(rest_pos, clampf(dt * 12.0, 0.0, 1.0))
		right_hand.rotation = right_hand.rotation.lerp(rest_rot, clampf(dt * 12.0, 0.0, 1.0))
	# Relax the free hand below the sightline until an oyster needs support.
	var ready := held_model != null
	if stab <= 0.0:
		var hand_target := left_rest_pos if ready else left_rest_pos + Vector3(-0.026, -0.12, 0.046)
		left_hand.position = left_hand.position.lerp(hand_target, minf(1.0, dt * 12.0))
	left_hand.rotation.z = lerpf(left_hand.rotation.z, -0.28 if ready else -0.93, minf(1.0, dt * 9.0))
	_shuck_fx(dt)
	_bucket_fx(dt)

## The oyster bucket hangs from the off hand and visibly fills as you rake.
func _build_bucket() -> void:
	bucket = Node3D.new()
	bucket.scale = Vector3.ONE * BUCKET_SCALE
	sway_root.add_child(bucket)
	var tin := Color("6f8f8a")
	bucket.add_child(MeshFactory.loft([[0, 0.07, 0.07], [0.15, 0.092, 0.092], [0.16, 0.097, 0.097]], tin, Vector3.ZERO, Vector3.ZERO, 12))
	bucket.add_child(MeshFactory.cylinder(0.098, 0.012, Color("4e6866"), Vector3(0, 0.155, 0)))
	for y in [0.04, 0.11]:
		bucket.add_child(MeshFactory.cylinder(0.08 + y * 0.15, 0.006, Color("4e6866"), Vector3(0, y, 0)))
	bucket.add_child(MeshFactory.cylinder(0.088, 0.004, Color("2b2b26"), Vector3(0, 0.162, 0)))
	# wire handle up into the glove
	var ring := TorusMesh.new()
	ring.inner_radius = 0.091
	ring.outer_radius = 0.099
	var wire := MeshInstance3D.new()
	wire.mesh = ring
	wire.material_override = MeshFactory.material(Color("3b3b38"), 0.5, 0.6)
	wire.position = Vector3(0, 0.16, 0)
	wire.rotation.x = PI * 0.5
	bucket.add_child(wire)
	bucket_fill = Node3D.new()
	bucket.add_child(bucket_fill)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 9:
		var shell := MeshFactory.sphere(0.034, Color("8e9a9c").darkened(rng.randf() * 0.25), Vector3(rng.randf_range(-0.055, 0.055), 0.165 + i * 0.007, rng.randf_range(-0.055, 0.055)), Vector3(1.2, 0.55, 1.4))
		shell.rotation.y = rng.randf() * TAU
		bucket_fill.add_child(shell)

func set_bucket(fill: float, on: bool) -> void:
	bucket_on = on
	var n := ceili(clampf(fill, 0.0, 1.0) * 9.0)
	if n > bucket_count:
		bucket_bump = 1.0
	bucket_count = n
	for i in bucket_fill.get_child_count():
		(bucket_fill.get_child(i) as Node3D).visible = i < n

func _bucket_fx(dt: float) -> void:
	var show := bucket_on and held_model == null
	bucket.visible = show
	left_grip.visible = show
	left_hand.visible = not show
	if show:
		# the fist carries the handle; the bucket hangs straight down from it like a pendulum
		left_grip.position = left_grip.position.lerp(CARRY_POS + Vector3(sway.x * 0.4, -sway.y * 0.3, 0), minf(1.0, dt * 14.0))
		left_grip.rotation = Vector3(0.15, -1.1, 0.12)
		# the bail runs through the closed fingers: hang the bucket from the fist's bar
		var grip := left_grip.transform * MeshFactory.GRIP
		var bar := left_grip.transform.basis.x.normalized()
		bucket_yaw = atan2(-bar.z, bar.x)
		bucket.position = grip - Vector3(0, 0.255 * BUCKET_SCALE, 0)
	else:
		left_grip.position = CARRY_POS + Vector3(0, -0.25, 0.1)
	bucket_bump = maxf(0.0, bucket_bump - dt * 5.0)
	bucket.scale = Vector3.ONE * BUCKET_SCALE * (1.0 + 0.08 * sin(bucket_bump * PI))
	bucket.rotation = Vector3(0.06 - sway.y * 2.0, bucket_yaw, sin(t * 2.2) * 0.03 + sway.x * 2.0)

func _shuck_fx(dt: float) -> void:
	t += dt
	# the held oyster jolts on each stab
	jolt = maxf(0.0, jolt - dt * 6.0)
	if jolt > 0.0:
		var j := jolt * jolt
		held_slot.position += Vector3(sin(t * 61.0) * 0.012, cos(t * 47.0) * 0.008, 0) * j
		held_slot.rotation += Vector3(0, 0, sin(t * 53.0) * 0.12 * j)
	# lid creeps open with progress, then pops when the oyster opens (show_oyster(open=true))
	if held_model != null and not held_open:
		var lid: Node3D = held_model.get_node_or_null("Lid")
		lid_open = lerpf(lid_open, shuck_k, clampf(dt * 10.0, 0.0, 1.0))
		if lid:
			lid.rotation.x = deg_to_rad(-26.0 * lid_open) + sin(t * 40.0) * 0.04 * jolt
	elif held_model == null:
		lid_open = 0.0
	# gold glint on a PERFECT
	glint = maxf(0.0, glint - dt * 3.0)
	glint_light.light_energy = glint * 0.31 + (0.08 if aim_on and aim_hot else 0.0)
