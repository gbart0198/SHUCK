extends Node3D
class_name GambleTable
## Old Gus's table at HQ: the grumpy fisherman, a felt-topped table under a lamp, and the props the
## games use (dice that tumble across the felt, cards that fly off the deck and flip). Visual only:
## the rules are in GambleGame subclasses. Local layout: the table is centred on the origin, Gus sits
## on the +Z side facing -Z, you stand on the -Z side.

const TOP_Y := 0.86
const DIE := 0.13
const CARD := Vector2(0.2, 0.29)
const PLAYER_STAND := Vector3(0, 0, -1.65)

var gus: Node3D
var dice: Array[Node3D] = []
var cards: Array[Node3D] = []
var deck_pile: Node3D
var _gus_t := 0.0
var stake_label: Label3D
var note_label: Label3D
var hole: Node3D         # Gus's face-down blackjack card

func _ready() -> void:
	var wood := Color(0.33, 0.23, 0.15)
	# table: plank top with a green felt inset, four legs
	add_child(MeshFactory.box(Vector3(1.9, 0.08, 1.15), wood, Vector3(0, TOP_Y - 0.04, 0)))
	add_child(MeshFactory.box(Vector3(1.7, 0.012, 0.95), Color(0.12, 0.27, 0.2), Vector3(0, TOP_Y + 0.006, 0)))
	for x in [-0.85, 0.85]:
		for z in [-0.48, 0.48]:
			add_child(MeshFactory.box(Vector3(0.08, TOP_Y - 0.08, 0.08), wood.darkened(0.2), Vector3(x, (TOP_Y - 0.08) * 0.5, z)))
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(1.9, TOP_Y, 1.15)
	cs.shape = sh
	cs.position = Vector3(0, TOP_Y * 0.5, 0)
	body.add_child(cs)
	add_child(body)
	# Gus's crate seat, a bait bucket, his lamp and his sign
	add_child(MeshFactory.box(Vector3(0.6, 0.45, 0.5), wood.darkened(0.1), Vector3(0, 0.225, 1.05)))
	add_child(MeshFactory.cylinder(0.2, 0.35, Color(0.4, 0.42, 0.4), Vector3(0.75, 0.175, 1.0)))
	add_child(MeshFactory.box(Vector3(0.1, 2.6, 0.1), wood.darkened(0.3), Vector3(-1.05, 1.3, 0.75)))
	add_child(MeshFactory.box(Vector3(0.7, 0.06, 0.06), wood.darkened(0.3), Vector3(-0.75, 2.58, 0.75)))
	WorldBuilder.lamp(self, Vector3(-0.84, 2.08, 0.75), Color(1, 0.8, 0.5), 0.65, 4.5)
	add_child(MeshFactory.box(Vector3(2.02, 0.46, 0.08), Color("263f44"), Vector3(0, 2.2, 1.55)))
	add_child(MeshFactory.box(Vector3(0.1, 2.4, 0.1), wood.darkened(0.3), Vector3(-0.9, 1.2, 1.6)))
	add_child(MeshFactory.box(Vector3(0.1, 2.4, 0.1), wood.darkened(0.3), Vector3(0.9, 1.2, 1.6)))
	add_child(WorldBuilder.sign_text("OLD GUS", Color(0.94, 0.91, 0.83), Vector3(0, 2.2, 1.5), PI))
	_build_gus()
	stake_label = Label3D.new()
	stake_label.font = UiKit.sign_font()
	stake_label.font_size = UiKit.WORLD
	stake_label.pixel_size = 0.00105
	stake_label.modulate = Color("f2c14e")
	stake_label.outline_size = 8
	stake_label.outline_modulate = Color("1d2a1f")
	stake_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stake_label.width = 600.0
	# a little chalk slate on the felt: the stake and the state of the hand (Gus only grunts).
	# header (stake, gold: money) over a divider, then the body (totals, cream), then a caption.
	var slate := Node3D.new()
	slate.position = Vector3(0.38, TOP_Y, 0.05)
	slate.rotation = Vector3(-0.32, PI, 0)
	add_child(slate)
	slate.add_child(MeshFactory.box(Vector3(0.69, 0.49, 0.025), Color("4a3524"), Vector3(0, 0.245, 0)))
	slate.add_child(MeshFactory.box(Vector3(0.64, 0.44, 0.03), Color("26302b"), Vector3(0, 0.245, 0)))
	slate.add_child(MeshFactory.box(Vector3(0.56, 0.012, 0.032), Color("8fa1a3"), Vector3(0, 0.335, 0)))
	note_label = Label3D.new()
	note_label.font = UiKit.font()
	note_label.font_size = UiKit.WORLD
	# Leave room for three lines of results below the stake.
	note_label.pixel_size = 0.0008
	note_label.modulate = Color("f3ead2")
	note_label.width = 0.58 / note_label.pixel_size
	note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note_label.position = Vector3(0, 0.15, 0.017)
	slate.add_child(note_label)
	stake_label.outline_size = 0
	stake_label.position = Vector3(0, 0.365, 0.017)
	slate.add_child(stake_label)
	# seat tags under the fixed card/dice rows: your side and Gus's side
	_add_seat_tag(Vector3(-0.30, TOP_Y, -0.44), "You")
	_add_seat_tag(Vector3(-0.30, TOP_Y, 0.44), "Gus")
	# the deck sits by Gus's right hand
	deck_pile = Node3D.new()
	deck_pile.position = Vector3(0.62, TOP_Y + 0.016, 0.22)
	add_child(deck_pile)
	for i in 6:
		var b := MeshFactory.box(Vector3(CARD.x, 0.006, CARD.y), Color("2f4552"), Vector3(0, float(i) * 0.007, 0))
		deck_pile.add_child(b)
	deck_pile.visible = false

## A small cream seat tag on the felt: a tilted mini-slate, reading from your side.
func _add_seat_tag(pos: Vector3, word: String) -> void:
	var mini := Node3D.new()
	mini.position = pos
	mini.rotation = Vector3(-0.45, PI, 0)
	add_child(mini)
	mini.add_child(MeshFactory.box(Vector3(0.17, 0.055, 0.012), Color("4a3524"), Vector3(0, 0.028, 0)))
	mini.add_child(MeshFactory.box(Vector3(0.15, 0.043, 0.014), Color("26302b"), Vector3(0, 0.028, 0)))
	var l := Label3D.new()
	l.text = word
	l.font = UiKit.font()
	l.font_size = UiKit.WORLD
	l.pixel_size = 0.00055
	l.modulate = Color("f3ead2")
	l.outline_size = 0
	l.double_sided = false
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.width = 260.0
	l.position = Vector3(0, 0.028, 0.009)
	mini.add_child(l)

func _build_gus() -> void:
	gus = Figures.person("gus")
	gus.position = Vector3(0, -0.42, 1.05)
	add_child(gus)
	for leg in ["LegL", "LegR"]:
		var l := gus.get_node_or_null(leg) as Node3D
		if l:
			l.rotation.x = PI * 0.5    # sitting: legs out under the table
	var head := gus.get_node_or_null("Head") as Node3D
	if head:
		head.add_child(MeshFactory.box(Vector3(0.04, 0.04, 0.22), Color(0.3, 0.18, 0.1), Vector3(0.12, -0.12, -0.36)))
		head.add_child(MeshFactory.box(Vector3(0.07, 0.09, 0.07), Color(0.3, 0.18, 0.1), Vector3(0.12, -0.08, -0.47)))
	_rest_arms()

func _rest_arms() -> void:
	for arm in ["ArmL", "ArmR"]:
		var a := gus.get_node_or_null(arm) as Node3D
		if a:
			a.rotation.x = 1.1     # forearms on the table

func _process(dt: float) -> void:
	_gus_t += dt
	var head := gus.get_node_or_null("Head") as Node3D
	if head:
		head.rotation.y = sin(_gus_t * 0.5) * 0.15
	# the gold rim follows your stake: the live chip stack wears it
	var share := -1.0
	if Counter.table != null and is_instance_valid(Counter.table):
		share = Counter.table.share
	for c in get_children():
		if c is ShopItem and str((c as ShopItem).id).begins_with("bet_"):
			var ring := (c as Node3D).get_node_or_null("LiveRing")
			if ring != null:
				(ring as Node3D).visible = is_equal_approx(share, float(str((c as ShopItem).id).trim_prefix("bet_")))

## Where the player stands to play, in world space, and the yaw to face the table.
## Where Gus's speech bubble hangs.
func speech_point() -> Node3D:
	var head := gus.get_node_or_null("Head") as Node3D
	var mark := head.get_node_or_null("Speech") as Node3D if head != null else null
	if mark == null and head != null:
		mark = Marker3D.new()
		mark.name = "Speech"
		mark.position = Vector3(0.3, 0.45, 0)
		head.add_child(mark)
	return mark

## The stake chalked on the felt in front of you.
func set_stake(amount: float, locked: bool, note := "") -> void:
	stake_label.text = ("In play  " if locked else "Stake  ") + Num.cash(amount)
	note_label.text = note

## A grumbling nod to go with each noise.
func mutter() -> void:
	var head := gus.get_node_or_null("Head") as Node3D
	if head == null:
		return
	var tw := head.create_tween()
	tw.tween_property(head, "rotation:x", 0.18, 0.1)
	tw.tween_property(head, "rotation:x", -0.06, 0.14)
	tw.tween_property(head, "rotation:x", 0.0, 0.12)

func stand_point() -> Vector3:
	return to_global(PLAYER_STAND)

# ------------------------------------------------------------------ Gus reacts
## You won: Gus slams the table and shakes his head. You lost: he leans back, arms up, laughing.
func react(player_won: bool) -> void:
	var a := gus.get_node_or_null("ArmL") as Node3D
	var b := gus.get_node_or_null("ArmR") as Node3D
	var head := gus.get_node_or_null("Head") as Node3D
	if a == null or b == null:
		return
	var tw := create_tween()
	if player_won:
		tw.tween_property(a, "rotation:x", 2.0, 0.12)
		tw.parallel().tween_property(b, "rotation:x", 2.0, 0.12)
		tw.tween_property(a, "rotation:x", 1.0, 0.08)
		tw.parallel().tween_property(b, "rotation:x", 1.0, 0.08)
		tw.tween_callback(func() -> void: Sfx.play("thud", -6.0, 0.8))
		if head:
			for i in 3:
				tw.tween_property(head, "rotation:z", 0.2 if i % 2 == 0 else -0.2, 0.1)
			tw.tween_property(head, "rotation:z", 0.0, 0.1)
	else:
		tw.tween_property(a, "rotation:x", 2.7, 0.2)
		tw.parallel().tween_property(b, "rotation:x", 2.7, 0.2)
		if head:
			tw.parallel().tween_property(head, "rotation:x", -0.3, 0.2)
		tw.tween_interval(0.5)
		tw.tween_property(a, "rotation:x", 1.1, 0.3)
		tw.parallel().tween_property(b, "rotation:x", 1.1, 0.3)
		if head:
			tw.parallel().tween_property(head, "rotation:x", 0.0, 0.3)

# ------------------------------------------------------------------ dice
## Throw two dice from your side; they tumble across the felt and land showing a and b.
## Returns how long the throw takes.
func roll_dice(values: Array) -> float:
	clear_cards()
	while dice.size() < 2:
		var d := _make_die()
		add_child(d)
		dice.append(d)
	var dur := 0.9
	for i in 2:
		var d: Node3D = dice[i]
		d.visible = true
		var side := -0.18 if i == 0 else 0.18
		var start := Vector3(side * 0.6, TOP_Y + 0.5, -0.75)
		var land := Vector3(side + randf_range(-0.12, 0.12), TOP_Y + 0.012 + DIE * 0.5, 0.05 + randf_range(-0.08, 0.1))
		var mid := (start + land) * 0.5 + Vector3(0, 0.3, 0)
		var bounce := land.lerp(start, 0.18) + Vector3(0, 0.12, 0)
		d.position = start
		d.quaternion = Quaternion(Vector3(randf(), randf(), randf()).normalized(), randf() * TAU)
		var final := Quaternion(Basis(Vector3.UP, randf() * TAU) * _face_up(int(values[i])))
		var spin := Quaternion(Vector3(randf() - 0.5, randf(), randf() - 0.5).normalized(), PI * 0.9)
		var tw := d.create_tween()
		tw.tween_property(d, "position", mid, dur * 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(d, "quaternion", d.quaternion * spin, dur * 0.35)
		tw.tween_property(d, "position", bounce, dur * 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(d, "quaternion", final * spin.inverse(), dur * 0.3)
		tw.tween_callback(func() -> void: Sfx.play("tock", -6.0, 1.3 + randf() * 0.2))
		tw.tween_property(d, "position", land, dur * 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)
		tw.parallel().tween_property(d, "quaternion", final, dur * 0.35)
	Sfx.play("swing", -8.0, 1.4)
	return dur

## The rotation that puts this face on top. Faces: +Y 1, -Y 6, +X 2, -X 5, +Z 3, -Z 4 (opposites sum to 7).
static func _face_up(v: int) -> Basis:
	match v:
		6: return Basis(Vector3.RIGHT, PI)
		2: return Basis(Vector3.BACK, PI * 0.5)
		5: return Basis(Vector3.BACK, -PI * 0.5)
		3: return Basis(Vector3.RIGHT, -PI * 0.5)
		4: return Basis(Vector3.RIGHT, PI * 0.5)
	return Basis.IDENTITY

## Which face points up right now (for tests).
static func face_showing(d: Node3D) -> int:
	var up := d.global_transform.basis.inverse() * Vector3.UP
	var faces := {1: Vector3.UP, 6: Vector3.DOWN, 2: Vector3.RIGHT, 5: Vector3.LEFT, 3: Vector3.BACK, 4: Vector3.FORWARD}
	var best := 1
	var bd := -2.0
	for k in faces.keys():
		var dot := up.normalized().dot(faces[k])
		if dot > bd:
			bd = dot
			best = int(k)
	return best

const PIPS := {1: [[0, 0]], 2: [[-1, -1], [1, 1]], 3: [[-1, -1], [0, 0], [1, 1]], 4: [[-1, -1], [1, -1], [-1, 1], [1, 1]],
	5: [[-1, -1], [1, -1], [0, 0], [-1, 1], [1, 1]], 6: [[-1, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [1, 1]]}

func _make_die() -> Node3D:
	var d := Node3D.new()
	d.add_child(MeshFactory.box(Vector3.ONE * DIE, Color(0.93, 0.9, 0.83)))
	var faces := {1: [Vector3.UP, Vector3.RIGHT, Vector3.BACK], 6: [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK],
		2: [Vector3.RIGHT, Vector3.UP, Vector3.BACK], 5: [Vector3.LEFT, Vector3.UP, Vector3.BACK],
		3: [Vector3.BACK, Vector3.RIGHT, Vector3.UP], 4: [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP]}
	var step := DIE * 0.27
	for v in faces.keys():
		var n: Vector3 = faces[v][0]
		var u: Vector3 = faces[v][1]
		var w: Vector3 = faces[v][2]
		for p in PIPS[v]:
			var pos := n * (DIE * 0.5) + u * float(p[0]) * step + w * float(p[1]) * step
			d.add_child(MeshFactory.box(Vector3.ONE * DIE * 0.17, Color(0.12, 0.1, 0.1) if v != 1 else Color("a8553f"), pos))
	return d

# ------------------------------------------------------------------ cards
## Deal a card from the deck to a spot on the felt and flip it face up.
## who: "player" (your side) or "dealer" (Gus's side). slot shifts it sideways (war deals).
func deal_card(card: int, who: String, slot := 0, face_up := true, delay := 0.0) -> float:
	deck_pile.visible = true
	var c := _make_card(card)
	add_child(c)
	cards.append(c)
	if who == "dealer" and not face_up:
		hole = c
	var z := -0.22 if who == "player" else 0.24
	var target := Vector3(-0.38 + 0.25 * float(slot), TOP_Y + 0.018 + 0.003 * float(cards.size()), z)
	if who == "burn":   # burned cards fan out face down left of the dice
		target = Vector3(-0.62 + 0.05 * float(slot), TOP_Y + 0.018 + 0.003 * float(cards.size()), 0.0)
	c.position = deck_pile.position + Vector3(0, 0.05, 0)
	c.rotation = Vector3(0, 0, PI)      # face down
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void: Sfx.play("click", -10.0, 1.6))
	tw.tween_property(c, "position", target + Vector3(0, 0.12, 0), 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(c, "rotation:y", randf_range(-0.12, 0.12), 0.25)
	if face_up:
		tw.tween_property(c, "rotation:z", 0.0, 0.2)
	tw.tween_property(c, "position", target, 0.1)
	return delay + (0.55 if face_up else 0.35)

## Turn Gus's hole card over (blackjack). Returns when it has landed.
func flip_hole(delay := 0.0) -> float:
	if hole == null or not is_instance_valid(hole):
		return delay
	var c := hole
	hole = null
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void: Sfx.play("click", -8.0, 1.2))
	tw.tween_property(c, "position:y", c.position.y + 0.1, 0.12)
	tw.tween_property(c, "rotation:z", 0.0, 0.2)
	tw.tween_property(c, "position:y", c.position.y, 0.1)
	return delay + 0.45

func clear_cards() -> void:
	hole = null
	for c in cards:
		if is_instance_valid(c):
			c.queue_free()
	cards.clear()

func clear_dice() -> void:
	for d in dice:
		d.visible = false

func _make_card(card: int) -> Node3D:
	var c := Node3D.new()
	var red := WarGame.suit(card) in [1, 2]
	var ink := Color("a8553f") if red else Color(0.1, 0.1, 0.12)
	c.add_child(MeshFactory.box(Vector3(CARD.x, 0.004, CARD.y), Color(0.95, 0.93, 0.88)))
	# back (shows when face down): dusk navy with a cream border
	c.add_child(MeshFactory.box(Vector3(CARD.x * 0.86, 0.002, CARD.y * 0.88), Color("2f4552"), Vector3(0, -0.003, 0)))
	# face: rank in the corners, a suit shape in the middle
	for k in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = WarGame.short_name(card)
		l.font = UiKit.bold()
		l.font_size = UiKit.WORLD
		l.pixel_size = 0.00105
		l.modulate = ink
		l.outline_size = 0
		l.double_sided = false
		# lying flat, facing up, reading upright from your side (-Z); the far corner is turned around
		l.transform = Transform3D(Basis(Vector3(k, 0, 0), Vector3(0, 0, -k), Vector3(0, 1, 0)), Vector3(-k * CARD.x * 0.3, 0.0035, -k * CARD.y * 0.36))
		c.add_child(l)
	var s := _suit_shape(WarGame.suit(card), ink)
	s.position = Vector3(0, 0.003, 0)
	c.add_child(s)
	return c

## Little flat suit symbols made of primitives (the font has no suit glyphs).
func _suit_shape(suit: int, ink: Color) -> Node3D:
	var n := Node3D.new()
	var r := 0.026
	match suit:
		1:   # hearts: two lobes and a point
			n.add_child(MeshFactory.cylinder(r, 0.002, ink, Vector3(-r * 0.8, 0, -r * 0.5)))
			n.add_child(MeshFactory.cylinder(r, 0.002, ink, Vector3(r * 0.8, 0, -r * 0.5)))
			n.add_child(MeshFactory.box(Vector3(r * 2.1, 0.002, r * 2.1), ink, Vector3(0, 0, r * 0.45), Vector3(0, PI * 0.25, 0)))
		2:   # diamonds
			n.add_child(MeshFactory.box(Vector3(r * 1.8, 0.002, r * 1.8), ink, Vector3.ZERO, Vector3(0, PI * 0.25, 0)))
			n.scale = Vector3(0.8, 1, 1.25)
		0:   # spades: an upside-down heart and a stem
			n.add_child(MeshFactory.cylinder(r, 0.002, ink, Vector3(-r * 0.8, 0, r * 0.4)))
			n.add_child(MeshFactory.cylinder(r, 0.002, ink, Vector3(r * 0.8, 0, r * 0.4)))
			n.add_child(MeshFactory.box(Vector3(r * 2.1, 0.002, r * 2.1), ink, Vector3(0, 0, -r * 0.5), Vector3(0, PI * 0.25, 0)))
			n.add_child(MeshFactory.box(Vector3(r * 0.5, 0.002, r * 1.4), ink, Vector3(0, 0, r * 1.5)))
		3:   # clubs: three balls and a stem
			n.add_child(MeshFactory.cylinder(r * 0.85, 0.002, ink, Vector3(0, 0, -r * 0.9)))
			n.add_child(MeshFactory.cylinder(r * 0.85, 0.002, ink, Vector3(-r * 0.9, 0, r * 0.3)))
			n.add_child(MeshFactory.cylinder(r * 0.85, 0.002, ink, Vector3(r * 0.9, 0, r * 0.3)))
			n.add_child(MeshFactory.box(Vector3(r * 0.5, 0.002, r * 1.5), ink, Vector3(0, 0, r * 1.2)))
	return n
