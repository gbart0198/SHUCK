extends RefCounted
class_name Figures
## Faceted harbor crew and their mechanical helpers.

## Oilskins, canvas aprons and wool. Keep the rig pivots independent of the
## clothing: the same walk, carry and table animations drive every silhouette.
static func person(role: String, variant := 0) -> Node3D:
	var root := Node3D.new()
	root.name = "Person"
	var gus := role == "gus"
	var skipper := role == "coordinator"
	var cook := role == "shucker"
	var jacket := Color("b96436")
	var bib := Color("314c55")
	var cap := Color("d59a35")
	var skin: Color = [Color("bd7954"), Color("965538"), Color("df9c72"), Color("814735")][variant % 4]
	var hair: Color = [Color("51342c"), Color("352926"), Color("8e4832")][variant % 3]
	if gus:
		jacket = Color("364558")
		bib = Color("273746")
		skin = Color("c48767")
		hair = Color("c4bbae")
	elif cook:
		jacket = Color("ddd3b6")
		bib = Color("39716c")
		cap = Color("963f30")
	elif skipper:
		jacket = Color("273948")
		bib = Color("23313b")
		cap = Color("263342")
	else:
		jacket = jacket.lerp(Color("d89d3e"), (variant % 3) * 0.25)
	var stature := 1.0 if gus else (0.9 if skipper else 0.83 + (variant % 3) * 0.019)
	root.scale = Vector3.ONE * stature
	var boot := Color("232c32")
	var brass := Color("dbab58")
	for side: float in [-1.0, 1.0]:
		var hip := Node3D.new()
		hip.name = "LegL" if side < 0 else "LegR"
		hip.position = Vector3(0.155 * side, 0.9, 0)
		hip.add_child(MeshFactory.loft([[-0.62, 0.112, 0.13], [-0.42, 0.136, 0.154, -0.022],
			[-0.15, 0.157, 0.177], [0.055, 0.148, 0.166]], bib))
		hip.add_child(MeshFactory.loft([[-0.9, 0.143, 0.216, -0.062], [-0.82, 0.15, 0.227, -0.066],
			[-0.75, 0.142, 0.19, -0.043], [-0.68, 0.129, 0.144], [-0.45, 0.155, 0.16]], boot))
		hip.add_child(MeshFactory.cylinder(0.16, 0.045, jacket.darkened(0.23), Vector3(0, -0.46, 0)))
		root.add_child(hip)
		var arm := Node3D.new()
		arm.name = "ArmL" if side < 0 else "ArmR"
		arm.position = Vector3(0.397 * side, 1.57, 0)
		arm.rotation.z = side * 0.092
		arm.add_child(MeshFactory.loft([[-0.63, 0.108, 0.111, -0.051], [-0.37, 0.129, 0.135, 0.016],
			[-0.29, 0.14, 0.148], [-0.035, 0.16, 0.173], [0.093, 0.127, 0.145], [0.141, 0.071, 0.094]], jacket))
		arm.add_child(MeshFactory.cylinder(0.122, 0.089, brass if skipper else bib, Vector3(0, -0.594, -0.051)))
		arm.add_child(MeshFactory.loft([[-0.826, 0.064, 0.081, -0.093], [-0.761, 0.105, 0.128, -0.101],
			[-0.655, 0.111, 0.12, -0.069], [-0.608, 0.076, 0.077, -0.046]], skin if gus or skipper else Color("92522f")))
		root.add_child(arm)
	var waist := 0.41 if gus else 0.331
	root.add_child(MeshFactory.loft([[0.82, waist, 0.234], [1.04, waist + 0.028, 0.252, -0.012],
		[1.47, 0.366, 0.224], [1.61, 0.406, 0.206], [1.719, 0.211, 0.159]], jacket, Vector3.ZERO, Vector3.ZERO, 12))
	if not skipper and not gus:
		root.add_child(MeshFactory.loft([[0.73 if cook else 0.84, 0.36, 0.249],
			[1.06, 0.373, 0.265, -0.014], [1.22, 0.362, 0.254]], bib))
		root.add_child(MeshFactory.box(Vector3(0.432, 0.302, 0.042), bib, Vector3(0, 1.342, -0.233), Vector3(0.083, 0, 0)))
		for side: float in [-1.0, 1.0]:
			root.add_child(MeshFactory.box(Vector3(0.068, 0.279, 0.042), bib, Vector3(0.184 * side, 1.565, -0.193), Vector3(0.39, 0, -0.1 * side)))
			root.add_child(MeshFactory.sphere(0.025, brass, Vector3(side * 0.172, 1.446, -0.26)))
	else:
		for j in 3:
			for side: float in [-1.0, 1.0]:
				root.add_child(MeshFactory.sphere(0.026, brass, Vector3(0.128 * side, 1.12 + j * 0.176, -0.245 + j * 0.017)))
	root.add_child(MeshFactory.loft([[1.615, 0.227, 0.18], [1.70, 0.29, 0.252], [1.79, 0.258, 0.239]], Color("9f4735") if skipper or gus else jacket.darkened(0.23)))
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.98, -0.03)
	root.add_child(head)
	head.add_child(MeshFactory.loft([[-0.244, 0.132, 0.147, -0.034], [-0.163, 0.23, 0.213, -0.022],
		[0.012, 0.276, 0.262], [0.172, 0.257, 0.243], [0.242, 0.196, 0.189]], skin, Vector3.ZERO, Vector3.ZERO, 12))
	head.add_child(MeshFactory.sphere(0.25, hair, Vector3(0, 0.046, 0.077), Vector3(1.07, 0.98, 0.87)))
	for side: float in [-1.0, 1.0]:
		head.add_child(MeshFactory.sphere(0.061, skin, Vector3(side * 0.256, -0.018, 0), Vector3(0.83, 1.28, 0.78)))
		head.add_child(MeshFactory.sphere(0.036, Color("281e20"), Vector3(side * 0.112, 0.024, -0.239), Vector3(0.8, 1.32, 0.64)))
		head.add_child(MeshFactory.box(Vector3(0.117, 0.029, 0.039), hair, Vector3(side * 0.116, 0.098, -0.228), Vector3(0, -side * 0.39, side * (0.32 if gus else -0.12))))
	head.add_child(MeshFactory.sphere(0.073, skin.lerp(Color("bf5e40"), 0.45), Vector3(0, -0.041, -0.26), Vector3(1.08, 0.91, 1.02)))
	if gus or (not cook and variant % 3 == 0):
		head.add_child(MeshFactory.loft([[-0.363 if gus else -0.264, 0.122, 0.097, -0.102],
			[-0.218, 0.232, 0.212, -0.056], [-0.089, 0.267, 0.254, -0.018]], hair))
		for side: float in [-1.0, 1.0]:
			var tuft := MeshFactory.sphere(0.091, hair.lightened(0.092), Vector3(side * 0.09, -0.117, -0.258), Vector3(1.22, 0.54, 0.68))
			tuft.rotation.z = -side * 0.28
			head.add_child(tuft)
	else:
		head.add_child(MeshFactory.box(Vector3(0.087, 0.016, 0.015), hair, Vector3(0, -0.129, -0.247), Vector3(0, 0, 0.08)))
	if cook:
		head.add_child(MeshFactory.loft([[0.134, 0.279, 0.263], [0.29, 0.268, 0.253], [0.409, 0.166, 0.166, 0.05], [0.434, 0.072, 0.081, 0.085]], cap))
		head.add_child(MeshFactory.cylinder(0.294, 0.095, cap.lightened(0.07), Vector3(0, 0.19, 0)))
	elif skipper:
		head.add_child(MeshFactory.loft([[0.13, 0.271, 0.259], [0.247, 0.338, 0.337, -0.03], [0.334, 0.296, 0.3, -0.038]], cap))
		head.add_child(MeshFactory.sphere(0.245, boot, Vector3(0, 0.143, -0.17), Vector3(1.1, 0.11, 0.88)))
		head.add_child(MeshFactory.sphere(0.044, brass, Vector3(0, 0.241, -0.355)))
	else:
		head.add_child(MeshFactory.loft([[0.11, 0.393, 0.405, 0.058], [0.15, 0.394, 0.402, 0.055],
			[0.225, 0.279, 0.279], [0.362, 0.241, 0.234], [0.402, 0.172, 0.166]], cap, Vector3.ZERO, Vector3.ZERO, 12))
		head.add_child(MeshFactory.cylinder(0.282, 0.044, cap.darkened(0.3), Vector3(0, 0.246, 0)))
	return root

static func animate_walk(body: Node3D, t: float, amount: float) -> void:
	var s := sin(t) * 0.75 * amount
	for n in ["LegL", "ArmR"]:
		var a: Node3D = body.get_node_or_null(n)
		if a:
			a.rotation.x = s
	for n in ["LegR", "ArmL"]:
		var b: Node3D = body.get_node_or_null(n)
		if b:
			b.rotation.x = -s

static func animate_swing(body: Node3D, k: float) -> void:
	# k 1 → 0 over the swing; arm goes up then chops down
	var arm: Node3D = body.get_node_or_null("ArmR")
	if arm:
		arm.rotation.x = -2.4 * sin(k * PI) if k > 0.0 else arm.rotation.x

## The rake you carry. Attach to ArmR.
static func rake(color := Color(0.55, 0.36, 0.2), head_color := Color(0.75, 0.78, 0.8)) -> Node3D:
	var root := Node3D.new()
	root.name = "Rake"
	root.add_child(MeshFactory.cylinder(0.04, 1.5, color, Vector3(0, -0.5, -0.45), Vector3(PI * 0.5, 0, 0)))
	root.add_child(MeshFactory.box(Vector3(0.6, 0.06, 0.08), head_color, Vector3(0, -0.5, -1.2)))
	for i in 5:
		root.add_child(MeshFactory.box(Vector3(0.04, 0.18, 0.04), head_color, Vector3(-0.24 + i * 0.12, -0.6, -1.2)))
	return root

static func robot(body_color: Color, eye := Color(0.2, 1.0, 1.0)) -> Node3D:
	var root := Node3D.new()
	root.name = "Robot"
	var rubber := Color("232f37")
	var brass := Color("ba8347")
	for side: float in [-1, 1]:
		var wheel := Vector3(0.268 * side, 0.265, 0)
		var axle := Vector3(0, 0, PI * 0.5)
		root.add_child(MeshFactory.cylinder(0.265, 0.195, rubber, wheel, axle))
		root.add_child(MeshFactory.cylinder(0.15, 0.212, brass, wheel, axle))
	root.add_child(MeshFactory.loft([[0.36, 0.345, 0.29], [0.46, 0.477, 0.376], [1.095, 0.481, 0.397],
		[1.257, 0.347, 0.312], [1.29, 0.25, 0.232]], body_color, Vector3.ZERO, Vector3.ZERO, 8))
	for j in 3:
		root.add_child(MeshFactory.box(Vector3(0.35, 0.043, 0.032), rubber, Vector3(0, 0.686 + j * 0.099, -0.36)))
	root.add_child(MeshFactory.cylinder(0.2, 0.183, rubber, Vector3(0, 1.311, 0)))
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.55, 0)
	head.add_child(MeshFactory.loft([[-0.198, 0.255, 0.246], [-0.128, 0.354, 0.311], [0.122, 0.352, 0.312],
		[0.221, 0.255, 0.232], [0.258, 0.137, 0.14]], body_color.lightened(0.12)))
	var front := Vector3(PI * 0.5, 0, 0)
	head.add_child(MeshFactory.cylinder(0.197, 0.125, brass, Vector3(0, 0, -0.296), front))
	head.add_child(MeshFactory.cylinder(0.155, 0.13, rubber, Vector3(0, 0, -0.314), front))
	var lens := MeshFactory.sphere(0.112, eye, Vector3(0, 0, -0.369), Vector3(1, 1, 0.49))
	lens.material_override = MeshFactory.material(eye, 0.25, 0.2, eye * 0.54)
	head.add_child(lens)
	head.add_child(MeshFactory.cylinder(0.02, 0.35, Color(0.6, 0.6, 0.6), Vector3(0, 0.38, 0)))
	var bulb := MeshFactory.sphere(0.06, Color(1, 0.3, 0.3), Vector3(0, 0.58, 0))
	bulb.material_override = MeshFactory.material(Color(1, 0.3, 0.3), 0.3, 0.0, Color(1, 0.2, 0.2))
	head.add_child(bulb)
	root.add_child(head)
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.name = "ArmL" if side < 0 else "ArmR"
		arm.position = Vector3(0.55 * side, 1.1, 0)
		arm.add_child(MeshFactory.box(Vector3(0.16, 0.7, 0.16), Color(0.6, 0.62, 0.66), Vector3(0, -0.3, 0)))
		arm.add_child(MeshFactory.box(Vector3(0.26, 0.12, 0.26), Color(0.3, 0.3, 0.32), Vector3(0, -0.7, 0)))
		root.add_child(arm)
	return root

static func drone(color: Color) -> Node3D:
	var root := Node3D.new()
	root.add_child(MeshFactory.box(Vector3(0.7, 0.22, 0.7), color))
	var eye := MeshFactory.sphere(0.1, Color(0.2, 1, 0.6), Vector3(0, -0.08, -0.36))
	eye.material_override = MeshFactory.material(Color(0.2, 1, 0.6), 0.2, 0.0, Color(0.2, 1, 0.6))
	root.add_child(eye)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			root.add_child(MeshFactory.cylinder(0.04, 0.12, Color(0.3, 0.3, 0.3), Vector3(x * 0.42, 0.12, z * 0.42)))
			var prop := MeshFactory.cylinder(0.24, 0.02, Color(0.85, 0.85, 0.9, 1.0), Vector3(x * 0.42, 0.19, z * 0.42))
			prop.name = "Prop"
			root.add_child(prop)
	root.add_child(MeshFactory.crate(Vector3(0.36, 0.3, 0.36), Color(0.55, 0.38, 0.22)))
	root.get_child(root.get_child_count() - 1).position = Vector3(0, -0.36, 0)
	return root

## Small floaty pet models. Each gets googly eyes so they read as characters.
static func pet(id: String, color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Pet"
	match id:
		"hermit":
			var c := MeshFactory.crab()
			c.scale = Vector3.ONE * 1.8
			root.add_child(c)
			root.add_child(MeshFactory.shell(0.22, 0.26, 0.24, Color(0.95, 0.85, 0.7)))
			root.get_child(1).position = Vector3(0, 0.08, 0.05)
			_eyes(root, Vector3(0, 0.2, -0.22), 0.05)
		"gull":
			var g := MeshFactory.gull()
			g.scale = Vector3.ONE * 1.4
			root.add_child(g)
		"starfish":
			for i in 5:
				var a := TAU * float(i) / 5.0
				root.add_child(MeshFactory.box(Vector3(0.12, 0.08, 0.34), color, Vector3(sin(a) * 0.16, 0, cos(a) * 0.16), Vector3(0, a, 0)))
			_eyes(root, Vector3(0, 0.07, -0.02), 0.04)
		"narwhal":
			root.add_child(MeshFactory.sphere(0.24, color, Vector3.ZERO, Vector3(1.0, 0.85, 1.6)))
			root.add_child(MeshFactory.cylinder(0.03, 0.6, Color(1, 0.97, 0.85), Vector3(0, 0.08, -0.6), Vector3(PI * 0.5, 0, 0)))
			_eyes(root, Vector3(0, 0.1, -0.3), 0.05)
		"octopus", "kraken":
			var r := 0.24 if id == "octopus" else 0.34
			root.add_child(MeshFactory.sphere(r, color, Vector3(0, r * 0.6, 0), Vector3(1, 1.2, 1)))
			for i in 8:
				var a := TAU * float(i) / 8.0
				root.add_child(MeshFactory.box(Vector3(0.06, 0.06, r * 1.4), color.darkened(0.15),
					Vector3(sin(a) * r * 0.9, -r * 0.2, cos(a) * r * 0.9), Vector3(0.6, a, 0)))
			_eyes(root, Vector3(0, r * 0.8, -r * 0.85), 0.06 if id == "octopus" else 0.09)
			if id == "kraken":
				var crown := MeshFactory.cylinder(0.16, 0.1, Color(1, 0.85, 0.2), Vector3(0, r * 1.75, 0))
				crown.material_override = MeshFactory.material(Color(1, 0.85, 0.2), 0.2, 0.8, Color(0.6, 0.45, 0.1))
				root.add_child(crown)
		"lobster":
			root.add_child(MeshFactory.sphere(0.2, color, Vector3.ZERO, Vector3(1.0, 0.8, 1.8)))
			for side in [-1.0, 1.0]:
				root.add_child(MeshFactory.sphere(0.12, color.lightened(0.1), Vector3(0.26 * side, 0.02, -0.34), Vector3(1.0, 0.6, 1.4)))
			for m in root.get_children():
				(m as MeshInstance3D).material_override = MeshFactory.material(color, 0.15, 0.9, color * 0.35)
			_eyes(root, Vector3(0, 0.14, -0.3), 0.05)
		_:
			root.add_child(MeshFactory.sphere(0.24, color, Vector3.ZERO, Vector3(1.0, 0.9, 1.15)))
			if id == "puffer":
				for i in 10:
					var a := TAU * float(i) / 10.0
					root.add_child(MeshFactory.box(Vector3(0.04, 0.04, 0.14), color.darkened(0.25), Vector3(sin(a) * 0.25, cos(a * 2.0) * 0.08, cos(a) * 0.25), Vector3(0, a, 0)))
			if id == "otter" or id == "seal":
				root.add_child(MeshFactory.sphere(0.1, color.lightened(0.35), Vector3(0, -0.04, -0.22)))
			_eyes(root, Vector3(0, 0.08, -0.2), 0.05)
	return root

static func _eyes(root: Node3D, at: Vector3, r: float) -> void:
	for side in [-1.0, 1.0]:
		root.add_child(MeshFactory.sphere(r, Color.WHITE, at + Vector3(side * r * 1.4, 0, 0)))
		root.add_child(MeshFactory.sphere(r * 0.5, Color(0.05, 0.05, 0.08), at + Vector3(side * r * 1.4, 0, -r * 0.7)))
