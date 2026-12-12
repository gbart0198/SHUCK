extends RefCounted
class_name MeshFactory
## Procedural hard-surface props, faceted shells and tailored lofts.

static func material(color: Color, rough := 0.85, metallic := 0.0, emission := Color(0, 0, 0, 0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metallic
	if emission.a > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 2.0
	return m

static func box(size: Vector3, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = material(color)
	mi.position = pos
	mi.rotation = rot
	return mi

static func sphere(radius: float, color: Color, pos := Vector3.ZERO, scale := Vector3.ONE) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = radius
	sm.height = radius * 2.0
	sm.radial_segments = 12
	sm.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = sm
	mi.material_override = material(color)
	mi.position = pos
	mi.scale = scale
	return mi

static func cylinder(radius: float, height: float, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = material(color)
	mi.position = pos
	mi.rotation = rot
	return mi

static func quad(size: Vector2, color: Color, pos := Vector3.ZERO) -> MeshInstance3D:
	var qm := QuadMesh.new()
	qm.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = material(color)
	mi.position = pos
	return mi

## A flat-shaded, ridged shell dome: a centre fan plus rings, every face lit from above.
static func shell_mesh(rx: float, rz: float, h: float, segs := 20, rings := 3, ridges := 13) -> ArrayMesh:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	var at := func(ring: int, seg: int) -> Vector3:
		var t := float(ring) / float(rings)
		var a := TAU * float(seg % segs) / float(segs)
		var ripple := 1.0 + 0.06 * sin(a * ridges)
		var x := cos(a) * rx * t * ripple
		var z := sin(a) * rz * t * ripple
		var y := h * (1.0 - t * t) + 0.033 * sin(a * ridges) * t
		return Vector3(x, y, z)
	var add_tri := func(p0: Vector3, p1: Vector3, p2: Vector3) -> void:
		var n: Vector3 = (p1 - p0).cross(p2 - p0).normalized()
		if n.y < 0.0:
			var tmp := p1
			p1 = p2
			p2 = tmp
			n = -n
		# Godot treats clockwise (seen from the normal side) as front-facing
		for v: Vector3 in [p0, p2, p1]:
			verts.append(v)
			norms.append(n)
			# A pale growing lip over darker, irregular bands of nacre.
			var radial := Vector2(v.x / rx, v.z / rz).length()
			var tint := Color(0.94, 0.96, 1.0)
			if radial > 0.9:
				tint = Color(1.45, 1.31, 1.12)
			elif radial > 0.5:
				tint = Color(0.53, 0.64, 0.78)
			colors.append(tint)
	for seg in segs:
		add_tri.call(at.call(0, 0), at.call(1, seg), at.call(1, seg + 1))
		for ring in range(1, rings):
			var a: Vector3 = at.call(ring, seg)
			var b: Vector3 = at.call(ring, seg + 1)
			var c: Vector3 = at.call(ring + 1, seg)
			var d: Vector3 = at.call(ring + 1, seg + 1)
			add_tri.call(a, b, c)
			add_tri.call(b, d, c)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

static func shell(rx: float, rz: float, h: float, color: Color, flip := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = shell_mesh(rx, rz, h, 20, 3, 13)
	var mat := material(color.lightened(0.08), 0.38)
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	if flip:
		mi.scale = Vector3(1.0, -1.0, 1.0)
	return mi

## An oyster, closed or open, built from two ridged shell halves. The lid pivot is named "Lid".
static func oyster(shell_color: Color, meat_color: Color, open := false, sc := Vector3(1.0, 0.42, 1.25)) -> Node3D:
	var root := Node3D.new()
	root.name = "OysterModel"
	var ridge_color := shell_color.darkened(0.3)
	var bottom := shell(0.52, 0.66, 0.16, ridge_color, true)
	bottom.position = Vector3(0, 0.12, 0)
	bottom.scale = Vector3(sc.x, -sc.y, sc.z)
	root.add_child(bottom)
	var top_pivot := Node3D.new()
	top_pivot.name = "Lid"
	top_pivot.position = Vector3(0, 0.11, -0.52 * sc.z)
	top_pivot.rotation.x = deg_to_rad(-108.0 if open else 0.0)
	root.add_child(top_pivot)
	var top := shell(0.52, 0.66, 0.16, shell_color)
	top.position = Vector3(0, 0.02, 0.52 * sc.z)
	top.scale = Vector3(sc.x, sc.y, sc.z)
	top_pivot.add_child(top)
	root.add_child(cylinder(0.055, 0.16, ridge_color.darkened(0.2),
		Vector3(0, 0.10, -0.52 * sc.z), Vector3(0, 0, PI * 0.5)))
	var meat := sphere(0.40, meat_color, Vector3(0, 0.16, 0.04), Vector3(1.0, 0.34, 1.15))
	meat.name = "Meat"
	meat.material_override = material(meat_color, 0.55, 0.0, meat_color * 0.25)
	meat.visible = open
	root.add_child(meat)
	return root

static func meat_blob(color: Color) -> MeshInstance3D:
	var m := sphere(0.26, color, Vector3.ZERO, Vector3(1.0, 0.45, 1.2))
	m.material_override = material(color, 0.5, 0.0, color * 0.3)
	return m

static func pearl(color: Color, radius := 0.09) -> MeshInstance3D:
	var m := material(color, 0.15, 0.3)
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	var p := sphere(radius, color)
	p.material_override = m
	return p

static func plate(color := Color(0.95, 0.94, 0.90)) -> Node3D:
	var root := Node3D.new()
	root.add_child(cylinder(0.38, 0.035, color, Vector3.ZERO))
	root.add_child(cylinder(0.30, 0.04, Color(0.86, 0.88, 0.86), Vector3(0, 0.01, 0)))
	return root

static func knife(blade_color: Color, handle_color := Color(0.35, 0.22, 0.14)) -> Node3D:
	var root := Node3D.new()
	var blade := box(Vector3(0.034, 0.010, 0.30), blade_color, Vector3(0, 0, -0.17))
	blade.material_override = material(blade_color, 0.25, 0.85)
	root.add_child(blade)
	root.add_child(box(Vector3(0.03, 0.032, 0.15), handle_color, Vector3(0, -0.008, 0.05)))
	root.add_child(cylinder(0.012, 0.05, blade_color, Vector3(0, 0, -0.33), Vector3(PI * 0.5, 0, 0)))
	return root

## Faceted loft. Each section is [height, half width, half depth, optional depth offset].
## Offset sections let a sleeve bend, a toe project, or fingers curl around a handle.
static func loft(sections: Array, color: Color, pos := Vector3.ZERO, rot := Vector3.ZERO, sides := 10) -> MeshInstance3D:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var triangle := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var normal := (c - a).cross(b - a).normalized()
		for point: Vector3 in [a, b, c]:
			vertices.append(point)
			normals.append(normal)
	var previous := PackedVector3Array()
	for i in sections.size():
		var section: Array = sections[i]
		var center := Vector3(0, section[0], section[3] if section.size() > 3 else 0.0)
		var ring := PackedVector3Array()
		for j in sides:
			var a := TAU * (j + 0.5) / sides
			ring.append(center + Vector3(cos(a) * section[1], 0, sin(a) * section[2]))
		for j in sides:
			var k := (j + 1) % sides
			if i == 0:
				triangle.call(center, ring[k], ring[j])
			else:
				triangle.call(previous[j], previous[k], ring[j])
				triangle.call(previous[k], ring[k], ring[j])
			if i == sections.size() - 1:
				triangle.call(center, ring[j], ring[k])
		previous = ring
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var geometry := ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var part := MeshInstance3D.new()
	part.mesh = geometry
	part.material_override = material(color, 0.68)
	part.position = pos
	part.rotation = rot
	return part

## Where a closed fist holds things: a bar along the hand's X axis passes through here.
const GRIP := Vector3(0.0, -0.025, -0.118)

## A box from a to b (its long side), for knuckle-by-knuckle fingers.
static func _bone(a: Vector3, b: Vector3, w: float, t: float, color: Color) -> MeshInstance3D:
	var d := b - a
	var m := box(Vector3(w, t, d.length() + t * 0.55), color, (a + b) * 0.5)
	m.basis = Basis.looking_at(d.normalized(), Vector3.RIGHT)
	return m

## Four fingers curled around GRIP (radius fits a 0.022 bar) and a thumb locked over them.
static func _fist(root: Node3D, leather: Color) -> void:
	var r := 0.036
	var angles := [105.0, 42.0, -22.0, -85.0, -140.0]
	for i in 4:
		var x := (float(i) - 1.5) * 0.029
		var pts: Array[Vector3] = [Vector3(x, 0.032, -0.088)]
		var last := 5 if i < 3 else 4
		for k in last:
			var a := deg_to_rad(float(angles[k]))
			pts.append(GRIP + Vector3(x, r * sin(a), -r * cos(a)))
		var c := leather.darkened(0.03 * i)
		for k in pts.size() - 1:
			root.add_child(_bone(pts[k], pts[k + 1], 0.027, 0.026 - 0.002 * k, c))
	var thumb := [Vector3(-0.062, 0.004, -0.035), Vector3(-0.058, 0.03, -0.085), Vector3(-0.028, 0.038, -0.118), Vector3(0.0, 0.03, -0.138)]
	for k in thumb.size() - 1:
		root.add_child(_bone(thumb[k], thumb[k + 1], 0.031, 0.028, leather.lightened(0.07)))
## Waxed canvas sleeve, rolled cuff and salt-stained leather. The off hand cups
## the shell palm-up; the tool hand closes the fingers underneath the shaft.
static func hand(grip: bool) -> Node3D:
	var root := Node3D.new()
	var leather := Color("bb743e") if grip else Color("cc9254")
	var seam := Color("73442e")
	var fore := Vector3(-PI * 0.5, 0, 0)
	root.add_child(loft([[-0.82, 0.14, 0.129, -0.226], [-0.42, 0.115, 0.106, -0.065], [-0.24, 0.102, 0.085, -0.025],
		[-0.15, 0.083, 0.073], [-0.119, 0.09, 0.075], [-0.085, 0.071, 0.06]], Color("254956"), Vector3.ZERO, fore))
	root.add_child(loft([[-0.145, 0.096, 0.08], [-0.132, 0.098, 0.081], [-0.123, 0.094, 0.08]], Color("567877"), Vector3.ZERO, fore))
	root.add_child(loft([[-0.11, 0.09, 0.078], [-0.097, 0.092, 0.08], [-0.042, 0.066, 0.052]], seam, Vector3.ZERO, fore))
	root.add_child(loft([[-0.097, 0.093, 0.081], [-0.065, 0.083, 0.068]], leather, Vector3.ZERO, fore))
	root.add_child(cylinder(0.011, 0.006, Color("d9ae61"), Vector3(0, 0.072, 0.086)))
	root.add_child(loft([[-0.06, 0.063, 0.051], [0.006, 0.081, 0.054], [0.071, 0.086, 0.043],
		[0.095, 0.069, 0.034]], leather, Vector3.ZERO, fore))
	if grip:
		_fist(root, leather)
	else:
		for i in 4:
			var x := (i - 1.5) * 0.038
			var length := 0.098 - absf(i - 1.0) * 0.012
			var finger := loft([[0, 0.02, 0.027], [0.03, 0.021, 0.029, 0.006],
				[length * 0.78, 0.019, 0.023, 0.037 * 0.58], [length, 0.013, 0.014, 0.037]],
				leather.darkened(0.035 * i), Vector3(x, 0.001, -0.06), fore, 8)
			finger.rotation.y = -x * 1.6
			root.add_child(finger)
		var thumb := loft([[0, 0.029, 0.028], [0.045, 0.034, 0.033, 0.01],
			[0.093, 0.027, 0.024, 0.041], [0.109, 0.016, 0.018, 0.046]],
			leather.lightened(0.07), Vector3(0.055, 0.006, 0.015), fore, 8)
		thumb.rotation.y = -0.38
		root.add_child(thumb)
	if grip:
		# Reinforced patch across the backs of the knuckles.
		root.add_child(loft([[-0.018, 0.047, 0.008], [0.023, 0.069, 0.012], [0.051, 0.062, 0.007]],
			seam, Vector3(0, 0.046, 0), fore, 8))
	return root

static func gull() -> Node3D:
	var root := Node3D.new()
	root.add_child(sphere(0.16, Color(0.96, 0.96, 0.94), Vector3.ZERO, Vector3(1.0, 0.85, 1.7)))
	root.add_child(sphere(0.10, Color(0.98, 0.98, 0.96), Vector3(0, 0.08, -0.24)))
	root.add_child(box(Vector3(0.06, 0.03, 0.10), Color(0.95, 0.65, 0.2), Vector3(0, 0.06, -0.36), Vector3(0.25, 0, 0)))
	root.add_child(box(Vector3(0.55, 0.02, 0.16), Color(0.88, 0.89, 0.88), Vector3(-0.28, 0.04, 0.0), Vector3(0, 0.2, 0.1)))
	root.add_child(box(Vector3(0.55, 0.02, 0.16), Color(0.88, 0.89, 0.88), Vector3(0.28, 0.04, 0.0), Vector3(0, -0.2, -0.1)))
	root.add_child(box(Vector3(0.10, 0.02, 0.10), Color(0.9, 0.55, 0.2), Vector3(0, 0.0, 0.22), Vector3(0.3, 0, 0)))
	return root

static func crab() -> Node3D:
	var root := Node3D.new()
	root.add_child(sphere(0.14, Color(0.72, 0.25, 0.18), Vector3.ZERO, Vector3(1.3, 0.6, 1.0)))
	for i in 3:
		root.add_child(box(Vector3(0.03, 0.02, 0.22), Color(0.65, 0.2, 0.15),
			Vector3(-0.16 - i * 0.04, 0.0, 0.0), Vector3(0, 0.4 - i * 0.4, 0)))
		root.add_child(box(Vector3(0.03, 0.02, 0.22), Color(0.65, 0.2, 0.15),
			Vector3(0.16 + i * 0.04, 0.0, 0.0), Vector3(0, -0.4 + i * 0.4, 0)))
	return root

static func crate(size := Vector3(0.55, 0.5, 0.55), color := Color(0.34, 0.24, 0.16)) -> Node3D:
	var root := Node3D.new()
	# Inset planks between raised corner cleats. Larger outpost bins have an open rim.
	var big := size.x > 1.5
	var rail := size.y * 0.105
	root.add_child(box(Vector3(size.x * 0.95, size.y * 0.79, size.z * 0.95), color.darkened(0.45), Vector3(0, -size.y * 0.1, 0)))
	for row in 4:
		var y := size.y * (row - 1.5) * 0.25
		var slat := color.lightened(0.037 * (row % 3))
		if big:
			for side: float in [-1, 1]:
				root.add_child(box(Vector3(size.x, size.y * 0.232, 0.08), slat, Vector3(0, y, side * (size.z * 0.5 - 0.04))))
				root.add_child(box(Vector3(0.08, size.y * 0.232, size.z - 0.16), slat, Vector3(side * (size.x * 0.5 - 0.04), y, 0)))
		else:
			root.add_child(box(Vector3(size.x, size.y * 0.232, size.z), slat, Vector3(0, y, 0)))
	for side: float in [-1, 1]:
		for end: float in [-1, 1]:
			root.add_child(box(Vector3(rail, size.y * 1.022, rail), color.lightened(0.14), Vector3(side * size.x * 0.437, 0, end * size.z * 0.5)))
	return root
