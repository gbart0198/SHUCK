extends Area3D
class_name ShopItem
## Something you can pick off a counter or table: look at it for an info card (the HUD pins one
## to `tip_anchor()`), press interact to buy / play it, use for the alternate action.
## The booth decides what it means through the callables Counter wires in.

var booth := ""
var id := ""
var model: Node3D
var tag_label: Label3D
var name_label: Label3D
var tag_plate: MeshInstance3D
var tag_frame: MeshInstance3D
var info_fn: Callable          # () -> Dictionary {title, sub, lines, price, can, act, alt}
var press_fn: Callable         # (alt: bool) -> bool
var show_fn: Callable          # () -> bool   (optional: hidden items can't be picked)
var anchor_y := 0.45
var _hover := 0.0
var _t := 0.0
var _base_y := 0.0
var _tag_wide := 0.24

func setup(p_booth: String, p_id: String, p_model: Node3D, size: Vector3) -> ShopItem:
	booth = p_booth
	id = p_id
	model = p_model
	add_child(model)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = Vector3(0, size.y * 0.5, 0)
	add_child(cs)
	anchor_y = size.y + 0.08
	return self

func _ready() -> void:
	add_to_group("shop_items")
	collision_layer = 2
	collision_mask = 0
	monitoring = false
	input_ray_pickable = true
	_base_y = model.position.y
	_t = randf() * 5.0

## A little kraft price placard on the counter's front lip: the good's name small over its
## price, tilted up toward you. The goods stay inside the opening behind it.
## front: how far toward the customer the card leans (stall counters 0.30, the felt 0.0);
## wide: card width (stall counters 0.27, felt plaques 0.42).
## The hovered good's placard inverts: dusk-sea fill, cream text, sea-glass edge.
func add_tag(front := 0.30, lift := 0.03, wide := 0.24) -> void:
	# a muted kraft placard leaning on the counter's front lip, tilted toward the player
	var card := Node3D.new()
	card.position = Vector3(0, lift, -front)
	card.rotation.x = 0.38
	add_child(card)
	tag_frame = MeshFactory.box(Vector3(wide + 0.02, 0.145, 0.006), Color("7fa48c"), Vector3(0, 0.0625, 0.001))
	tag_frame.visible = false
	card.add_child(tag_frame)
	tag_plate = MeshFactory.box(Vector3(wide, 0.125, 0.008), Color("d9c49a"), Vector3(0, 0.0625, 0))
	card.add_child(tag_plate)
	name_label = Label3D.new()
	name_label.font = UiKit.sign_font()
	name_label.font_size = UiKit.WORLD
	name_label.pixel_size = 0.00065
	name_label.modulate = Color("203b4a")
	name_label.outline_size = 0
	name_label.double_sided = false
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.rotation.y = PI
	name_label.position = Vector3(0, 0.082, -0.006)
	name_label.width = 440.0
	card.add_child(name_label)
	tag_label = Label3D.new()
	tag_label.font = UiKit.sign_font()
	tag_label.font_size = UiKit.WORLD
	tag_label.pixel_size = 0.00095
	tag_label.modulate = Color("203b4a")
	tag_label.outline_size = 0
	tag_label.double_sided = false
	tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_label.rotation.y = PI
	tag_label.position = Vector3(0, 0.034, -0.006)
	tag_label.width = 440.0
	card.add_child(tag_label)
	_tag_wide = wide

func tip_anchor() -> Vector3:
	return global_position + Vector3(0, anchor_y, 0)

func info() -> Dictionary:
	return info_fn.call() if info_fn.is_valid() else {}

func press(alt := false) -> bool:
	if not available():
		return false
	var ok: bool = press_fn.call(alt) if press_fn.is_valid() else false
	if ok:
		Fx.burst(get_parent(), global_position + Vector3(0, anchor_y * 0.6, 0), UiKit.GOLD, 10, 1.2, 0.05)
		var tw := model.create_tween()
		tw.tween_property(model, "scale", Vector3.ONE * 1.25, 0.06)
		tw.tween_property(model, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return ok

## On display (it may be hidden until, say, the Robotics Lab exists).
func shown() -> bool:
	return not show_fn.is_valid() or bool(show_fn.call())

## Pickable: you must have stepped up to this stall (Gus's table checks its own state).
func available() -> bool:
	if booth != "gamble":
		var av := get_tree().get_first_node_in_group("avatar") as Avatar
		if av == null or av.counter != booth:
			return false
	return shown()

func _process(dt: float) -> void:
	_t += dt
	visible = shown()
	var pick := available()
	input_ray_pickable = pick
	collision_layer = 2 if pick else 0
	var av := get_tree().get_first_node_in_group("avatar") as Avatar
	var on := av != null and av.hovered == self
	_hover = move_toward(_hover, 1.0 if on else 0.0, dt * 6.0)
	model.position.y = _base_y + _hover * (0.04 + sin(_t * 4.0) * 0.012)
	model.rotation.y = sin(_t * 1.3) * 0.05 * _hover
	if tag_label != null and Engine.get_process_frames() % 20 == 0:
		var info := info()
		var t := str(info.get("tag", ""))
		var nm := str(info.get("title", ""))
		var span := _tag_wide - 0.04
		if t != tag_label.text:
			tag_label.text = t
			# shrink the price lettering until it fits on the card
			var w := tag_label.font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tag_label.font_size).x
			tag_label.pixel_size = minf(0.00095, span / maxf(1.0, w))
		if name_label != null and nm != name_label.text:
			name_label.text = nm
			var nw := name_label.font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, name_label.font_size).x
			name_label.pixel_size = minf(0.00065, span / maxf(1.0, nw))
		# the felt plaques carry the same word twice (title == tag): show it once
		if name_label != null:
			name_label.visible = nm != "" and nm != t
	# the hovered good's placard inverts: dusk-sea fill, cream text, sea-glass edge
	if tag_plate != null:
		var hot := _hover > 0.5
		var mat := tag_plate.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color("25312e") if hot else Color("d9c49a")
		if tag_frame != null:
			tag_frame.visible = hot
		var ink := Color("efe9dc") if hot else Color("203b4a")
		tag_label.modulate = ink
		if name_label != null:
			name_label.modulate = ink
