extends RefCounted
class_name UiKit
## SHUCK's interface is dock paperwork: chalkboards in wooden frames, kraft price tags,
## cream IOU slips, a tin sign for the money and paper notes. Every surface is a thing
## that could sit on the pier. Colour is reserved: gold means money, rust red means the shark.

# ---- chalk on slate (default surface)
const CREAM := Color("efe9dc")          # chalk white
const SAND := Color("e2cf9f")           # yellow chalk
const MUTED := Color("a7b0a6")          # rubbed-out chalk
const GREEN := Color("a9d1ad")          # "covered" / good news, chalk green
const RED := Color("e0694d")            # the shark
const GOLD := Color("f2c14e")           # money
const BLUE := Color("a9c4cb")
const ORANGE := Color("e2a77a")
const PINK := Color("dbb0b4")
const PURPLE := Color("bfb0d3")
# ---- ink on paper
const INK := Color("22303a")
const INK_SOFT := Color("5d5847")
const RUST := Color("a8402b")           # shark ink
const MONEY_INK := Color("8a5a0c")      # money ink on paper
const PAPER := Color("efe4c8")
const KRAFT := Color("c69d69")
const SLATE := Color("25312e")
# ---- legacy names still used by a few callers
const BG := Color(0.05, 0.09, 0.105, 0.96)
const PANEL := SLATE
const PANEL_LIGHT := Color("2c3936")
const HUD_BG := Color(0.05, 0.09, 0.105, 0.80)
const BORDER := Color("6e4b2e")         # frame wood
const ROPE := Color("a8875a")
const SHADOW := Color(0.01, 0.02, 0.03, 0.45)
const BTN := Color("c69d69")
const BTN_ACCENT := Color("c69d69")
const BTN_GOOD := Color("203b4a")
const NAVY := BTN_GOOD
const SEA_GLASS := Color("7fa48c")     # affirmative state, disclosures
const SEA_DEEP := Color("3f6b58")      # affirmative ink on paper/kraft ("Covered", "Signed on")
const CORAL := Color("b4633f")         # hazards and accents (never the shark)
const CHIP := Color("e3d0ac")          # sand chip fill for hazards and states
const RULE_INK := Color("c9b79a")      # hairlines on paper

## Four type sizes (at the 1600×900 design resolution).
const XS := 15  # Captions, keycaps and dense secondary detail
const S := 20   # Body copy, prompts and actions
const M := 30   # Headings and primary values
const L := 52   # Screen titles and hero figures
## Label3D raster resolution, not a screen size. Fit physical objects via pixel_size.
const WORLD := 64

static var _sign: FontVariation
static var _body: FontVariation
static var _bold: FontVariation
static var _boxes: Dictionary = {}

static func _face(file: String, weight := 0, tracking := 0) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = load(file)
	if weight > 0:
		f.variation_opentype = {"wght": weight}
	f.spacing_glyph = tracking
	f.fallbacks = [ThemeDB.fallback_font]
	return f

static func font() -> Font:
	if _body == null:
		_body = _face("res://fonts/DM-Sans.ttf", 520)
	return _body

static func bold() -> Font:
	if _bold == null:
		_bold = _face("res://fonts/DM-Sans.ttf", 720)
	return _bold

## Sign-painter capitals: headings, prices, world signs.
static func sign_font() -> Font:
	if _sign == null:
		_sign = _face("res://fonts/LilitaOne.ttf", 0, 1)
	return _sign

## Nine-patch from an art/ui SVG. `m` = texture margin, `pad` = content margin.
static func box(name: String, m: Vector4, pad: Vector4) -> StyleBoxTexture:
	var key := "%s|%s|%s" % [name, m, pad]
	if _boxes.has(key):
		return _boxes[key]
	var s := StyleBoxTexture.new()
	s.texture = load("res://art/ui/%s.svg" % name)
	s.texture_margin_left = m.x
	s.texture_margin_top = m.y
	s.texture_margin_right = m.z
	s.texture_margin_bottom = m.w
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	if name in ["paper", "kraft", "chalk"]:
		s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
		s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	_boxes[key] = s
	return s

static func paper_box(pad := 26) -> StyleBoxTexture:
	return box("paper", Vector4(14, 14, 16, 18), Vector4(pad, pad - 4, pad + 2, pad))

static func kraft_box(pad := 18) -> StyleBoxTexture:
	return box("kraft", Vector4(14, 14, 16, 18), Vector4(pad, pad - 2, pad + 2, pad))

static func chalk_box(pad := 30) -> StyleBoxTexture:
	return box("chalk", Vector4(16, 16, 18, 20), Vector4(pad, pad - 4, pad + 2, pad))

static func tin_box() -> StyleBoxTexture:
	return box("tin", Vector4(14, 14, 16, 16), Vector4(20, 12, 22, 16))

## A sheet of paper. Children should use INK colours.
static func paper(pad := 26) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", paper_box(pad))
	return p

static func kraft(pad := 18) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", kraft_box(pad))
	return p

## Index tabs: the selected page is cream paper, the rest are kraft.
static func tab_style(b: Button, active: bool) -> void:
	var on := box("tab_on", Vector4(16, 10, 16, 4), Vector4(22, 8, 22, 6))
	var off := box("tab_off", Vector4(16, 12, 16, 4), Vector4(22, 11, 22, 5))
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, on if active or state == "pressed" else off)
	b.add_theme_font_override("font", bold())
	b.add_theme_color_override("font_color", INK if active else Color(INK, 0.72))
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)

static func rule(color := Color(CREAM, 0.25), width := 0, height := 1) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(width, height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = S
	t.default_font = font()
	t.set_font("font", "Button", bold())
	t.set_font("font", "OptionButton", bold())
	t.set_color("font_color", "Label", CREAM)
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color(INK, 0.5))
	t.set_color("font_color", "CheckBox", CREAM)
	t.set_constant("line_spacing", "Label", -2)
	# 6px themed scroll thumb (rope) on a faint track.
	var track := style(Color(0, 0, 0, 0.18), Color(0, 0, 0, 0), 3, 0)
	track.content_margin_left = 3
	track.content_margin_right = 3
	t.set_stylebox("scroll", "VScrollBar", track)
	t.set_stylebox("grabber", "VScrollBar", style(Color(ROPE, 0.8), Color(0, 0, 0, 0), 3, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", style(ROPE.lightened(0.15), Color(0, 0, 0, 0), 3, 0))
	t.set_stylebox("grabber_pressed", "VScrollBar", style(SAND, Color(0, 0, 0, 0), 3, 0))
	# Sliders: 8px track, sea-glass fill.
	var sl := style(Color(0.06, 0.13, 0.12, 0.55), Color(0, 0, 0, 0), 4, 0)
	sl.content_margin_top = 4
	sl.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", sl)
	t.set_stylebox("grabber_area", "HSlider", style(SEA_GLASS, Color(0, 0, 0, 0), 4, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", style(SEA_GLASS.lightened(0.12), Color(0, 0, 0, 0), 4, 0))
	var menu := box("paper", Vector4(14, 14, 16, 18), Vector4(10, 10, 12, 12))
	t.set_stylebox("panel", "PopupMenu", menu)
	t.set_stylebox("hover", "PopupMenu", style(Color(INK, 0.12), Color(0, 0, 0, 0), 3, 0))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_font("font", "PopupMenu", font())
	t.set_font_size("font_size", "PopupMenu", S)
	var tip := box("paper", Vector4(14, 14, 16, 18), Vector4(16, 10, 18, 14))
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", INK)
	return t

static func style(bg: Color, border: Color = BORDER, radius := 10, border_w := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.anti_aliasing = true
	return s

## The default surface: a chalkboard in a wooden frame. Light (chalk) text reads on it.
static func panel(_bg := PANEL, _border := BORDER) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", chalk_box())
	return p

static func label(text: String, size := S, color := CREAM, _outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

## Sign-painted heading.
static func title(text: String, size := M, color := CREAM) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", sign_font())
	return l

## Small capitals for captions on forms ("IN THE BANK", "HARBOR REPORT").
static func tag(text: String, color := SAND, size := XS) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", bold())
	return l

## A rubber stamp: thick border, slightly crooked, ink colour.
static func stamp(text: String, color := RUST, size := L) -> PanelContainer:
	var p := PanelContainer.new()
	var s := style(Color.TRANSPARENT, Color(color, 0.85), 6, 4)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 2
	s.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", s)
	var l := title(text, size, Color(color, 0.85))
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.rotation = deg_to_rad(-8)
	return p

## Slam something onto the page: big and crooked, then settle with a thud.
static func thump(c: Control, angle := -8.0) -> void:
	c.pivot_offset = c.size * 0.5
	c.scale = Vector2.ONE * 2.2
	c.modulate.a = 0.0
	c.rotation = deg_to_rad(angle - 10.0)
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(c, "modulate:a", 1.0, 0.08)
	tw.tween_property(c, "rotation", deg_to_rad(angle), 0.16)
	tw.chain().tween_property(c, "scale", Vector2.ONE * 1.04, 0.05)
	tw.chain().tween_property(c, "scale", Vector2.ONE, 0.08)

## Slide a sheet in from below with a little tilt, like it was dropped on the table.
static func drop_in(c: Control, from := Vector2(0, 60), angle := 0.0) -> void:
	c.pivot_offset = c.size * 0.5
	var target := c.position
	c.position = target + from
	c.modulate.a = 0.0
	c.rotation = deg_to_rad(angle + 3.0)
	var tw := c.create_tween().set_parallel(true)
	tw.tween_property(c, "position", target, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", 1.0, 0.12)
	tw.tween_property(c, "rotation", deg_to_rad(angle), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func button(text: String, cb: Callable, size := S, color := ORANGE) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", bold())
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	paint(b, color)
	b.pressed.connect(cb)
	b.pressed.connect(func() -> void: Sfx.play("click", -12.0))
	return b

## Buttons are tags. Navy = go, rust = shark business, kraft = everything else.
static func paint(b: Button, color: Color) -> void:
	var kind := "kraft"
	if color == GREEN or color == BTN_GOOD:
		kind = "navy"
	elif color == RED or color == RUST:
		kind = "rust"
	var m := Vector4(12, 8, 10, 10)
	var pad := Vector4(20, 7, 16, 10)
	b.add_theme_stylebox_override("normal", box("tag_" + kind, m, pad))
	b.add_theme_stylebox_override("hover", box("tag_%s_hover" % kind, m, pad))
	b.add_theme_stylebox_override("pressed", box("tag_%s_hover" % kind, m, pad + Vector4(0, 2, 0, -2)))
	b.add_theme_stylebox_override("disabled", box("tag_dim", m, pad))
	var ink := INK if kind == "kraft" else PAPER
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.55))

static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v

## Primary (cream paper), confirm (navy), destructive outline (rust border, armed = solid rust),
## affirmative (sea-glass). Kraft stays the default secondary tag.
static func paint_primary(b: Button) -> void:
	var m := Vector4(12, 8, 10, 10)
	var pad := Vector4(20, 7, 16, 10)
	b.add_theme_stylebox_override("normal", box("tag_paper", m, pad))
	b.add_theme_stylebox_override("hover", box("tag_kraft_hover", m, pad))
	b.add_theme_stylebox_override("pressed", box("tag_kraft_hover", m, pad + Vector4(0, 2, 0, -2)))
	b.add_theme_stylebox_override("disabled", box("tag_dim", m, pad))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, INK)
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.55))

static func paint_flat(b: Button, bg: Color, border: Color, ink: Color, border_w := 2, radius := 6) -> void:
	var n := style(bg, border, radius, border_w)
	var h := style(bg.lightened(0.08) if bg.a > 0.0 else Color(ink, 0.08), border.lightened(0.1), radius, border_w)
	n.content_margin_top = 7
	n.content_margin_bottom = 8
	h.content_margin_top = 7
	h.content_margin_bottom = 8
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", style(Color(bg, bg.a * 0.35), Color(border, 0.35), radius, border_w))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, ink)
	b.add_theme_color_override("font_disabled_color", Color(ink, 0.4))

## Destructive action. Unarmed: rust outline and rust text. Armed: solid rust.
static func paint_danger(b: Button, armed := false, on_paper := false) -> void:
	if armed:
		paint(b, RUST)
	else:
		paint_flat(b, Color.TRANSPARENT, RUST, RUST if on_paper else Color("d98a6a"), 1)

static func paint_seaglass(b: Button) -> void:
	paint_flat(b, Color("3f5d50"), SEA_GLASS, CREAM, 2)

## A quiet disclosure / navigation link: sea-glass text, no fill.
static func link(text: String, cb: Callable, size := XS) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", bold())
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxEmpty.new()
		s.content_margin_left = 2
		s.content_margin_right = 2
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", Color("9cbfb0"))
	b.add_theme_color_override("font_hover_color", CREAM)
	b.add_theme_color_override("font_pressed_color", CREAM)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(cb)
	b.pressed.connect(func() -> void: Sfx.play("click", -12.0))
	return b

## A small sand chip for hazards, states and tags on paper/kraft ("Flooded", "4 hazards").
static func pill(text: String, ink := INK, fill := CHIP, size := XS) -> PanelContainer:
	var p := PanelContainer.new()
	var s := style(fill, Color(INK_SOFT, 0.45), 4, 1)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 2
	s.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", s)
	var l := tag(text, ink, size)
	l.name = "Text"
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## A kraft backing for prompts that sit over the 3D scene. Never leave prompt text bare on the world.
static func prompt_box() -> StyleBoxFlat:
	var s := style(Color(0.07, 0.11, 0.12, 0.72), Color(ROPE, 0.55), 8, 1)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 5
	s.content_margin_bottom = 6
	return s

## Ledger row: label, dotted leader, right-aligned value (one right edge per column).
static func leader_row(label_text: String, value: String, value_color := INK, label_color := INK_SOFT, size := S) -> HBoxContainer:
	var h := hbox(6)
	var l := label(label_text, size, label_color)
	l.name = "Label"
	h.add_child(l)
	var d := Leader.new()
	d.color = Color(label_color, 0.35)
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.custom_minimum_size = Vector2(16, size)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(d)
	var v := title(value, size, value_color)
	v.name = "Value"
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(v)
	return h

class Leader extends Control:
	var color := Color(0, 0, 0, 0.3)
	func _draw() -> void:
		var y := size.y * 0.72
		var x := 2.0
		while x < size.x - 2.0:
			draw_rect(Rect2(x, y, 2, 2), color)
			x += 6.0

## A vertical fade, pinned over the bottom of a scroll area so rows dissolve instead of being sliced.
static func fade(color: Color, height := 28) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(color, 0.0))
	g.set_color(1, color)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 8
	tex.height = 32
	var r := TextureRect.new()
	r.texture = tex
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.custom_minimum_size = Vector2(0, height)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## A slim gauge with a visible track (so an empty bar still reads as a bar).
static func gauge(fill: Color, height := 6.0) -> Bar:
	var b := bar(fill, height)
	b.min_fill = 0.04
	b.track = Color(0, 0, 0, 0.16)
	b.edge = Color(0, 0, 0, 0.12)
	return b

static func spacer(min_x := 0, min_y := 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(min_x, min_y)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## A small keycap, e.g. [E], used in prompts and the tutorial.
static func keycap(text: String) -> PanelContainer:
	var p := PanelContainer.new()
	var s := style(Color("d9c094"), Color("6e4b2e"), 4, 1)
	s.border_width_bottom = 3
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	p.add_child(tag(text, INK))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

## A pill-shaped value chip ("$1.2K", "12 pearls").
static func chip(text: String, color := CREAM, size := S) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box("tin", Vector4(14, 14, 16, 16), Vector4(16, 6, 18, 9)))
	var l := title(text, size, color)
	l.name = "Text"
	p.add_child(l)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

static func set_chip(c: PanelContainer, text: String) -> void:
	(c.get_node("Text") as Label).text = text

## A hand-drawn wave line, used as a divider under headings.
static func wave(color := BORDER, height := 10.0) -> Control:
	var w := Wave.new()
	w.color = color
	w.custom_minimum_size = Vector2(0, height)
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return w

## A slim rounded fill bar (bucket, Dock Bin, Meat Crate).
static func bar(fill: Color, height := 8.0) -> Bar:
	var b := Bar.new()
	b.fill = fill
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

static func rarity_color(r: int) -> Color:
	return Catalog.RARITIES[clampi(r, 0, Catalog.RARITIES.size() - 1)].color

## Anchor a control to a preset and offset it from that anchor point.
static func anchor(c: Control, preset: int, off: Vector2) -> void:
	c.set_anchors_preset(preset)
	var sz := c.custom_minimum_size
	c.offset_left = off.x
	c.offset_top = off.y
	c.offset_right = off.x + sz.x
	c.offset_bottom = off.y + sz.y
	if preset in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT, Control.PRESET_CENTER_BOTTOM, Control.PRESET_BOTTOM_WIDE]:
		c.grow_vertical = Control.GROW_DIRECTION_BEGIN

## Rounded track + fill drawn with style boxes (used by HUD bars and meters).
static func draw_bar(ci: CanvasItem, r: Rect2, k: float, fill: Color, track := Color(0.03, 0.06, 0.07, 0.85), edge := BORDER) -> void:
	var rad := int(r.size.y * 0.5)
	var t := style(track, edge, rad, 1)
	ci.draw_style_box(t, r)
	k = clampf(k, 0.0, 1.0)
	if k > 0.0:
		var fr := Rect2(r.position + Vector2(2, 2), Vector2(maxf(r.size.y - 4.0, (r.size.x - 4.0) * k), r.size.y - 4.0))
		var f := style(fill, Color(0, 0, 0, 0), maxi(1, rad - 2), 0)
		ci.draw_style_box(f, fr)
		# a thin highlight like wet light on the top edge
		ci.draw_line(fr.position + Vector2(rad, 1), fr.position + Vector2(fr.size.x - rad, 1), Color(1, 1, 1, 0.18), 1.0)


class Wave extends Control:
	var color := Color(0.42, 0.37, 0.27)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var pts := PackedVector2Array()
		var steps := int(w / 6.0) + 1
		for i in steps + 1:
			var x := minf(w, float(i) * 6.0)
			pts.append(Vector2(x, h * 0.5 + sin(x / w * TAU * maxf(3.0, w / 90.0)) * h * 0.3))
		if pts.size() >= 2:
			draw_polyline(pts, color, 2.0, true)


class Bar extends Control:
	var fill := Color(0.47, 0.82, 0.68)
	var value := 0.0
	var min_fill := 0.0
	var track := Color(0.03, 0.06, 0.07, 0.85)
	var edge := BORDER

	func set_value(v: float) -> void:
		if not is_equal_approx(v, value):
			value = v
			queue_redraw()

	func _draw() -> void:
		UiKit.draw_bar(self, Rect2(Vector2.ZERO, size), maxf(value, min_fill) if value > 0.0 else value, fill, track, edge)


## A small hand-drawn glyph (no emoji fonts needed): coin, oyster, meat, pearl, shell, crew, spark.
static func icon(kind: String, px := 22.0) -> Icon:
	var i := Icon.new()
	i.kind = kind
	i.custom_minimum_size = Vector2(px, px)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return i


class Icon extends Control:
	var kind := "coin"
	var heading := 0.0

	static func _oval(c: Vector2, r: Vector2, n := 20) -> PackedVector2Array:
		var p := PackedVector2Array()
		for k in n:
			var a := TAU * float(k) / float(n)
			p.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
		return p

	func _draw() -> void:
		var s := minf(size.x, size.y)
		var c := size * 0.5
		var u := s / 22.0
		match kind:
			"sun":
				var horizon := c + Vector2(0, 3 * u)
				draw_arc(horizon, 5.4 * u, PI, TAU, 18, GOLD, 1.6 * u, true)
				for j in 5:
					var ray := Vector2.RIGHT.rotated(PI + (j + 1) * PI / 6)
					draw_line(horizon + ray * 7.4 * u, horizon + ray * 9.3 * u, GOLD, 1.4 * u, true)
				for j in 3:
					var span := (10 - j * 3) * u
					draw_line(horizon + Vector2(-span, j * 2.5 * u), horizon + Vector2(span, j * 2.5 * u), SAND, 1.25 * u, true)
			"bearing":
				draw_circle(c, u * 10, Color("e8ca8f"))
				var points := PackedVector2Array()
				for pt: Vector2 in [Vector2(0, -7), Vector2(5, 5), Vector2(0, 3), Vector2(-5, 5)]:
					points.append(c + pt.rotated(heading) * u)
				draw_colored_polygon(points, Color("183238"))
			"basket":
				draw_arc(c + Vector2(0, -3) * u, 6.5 * u, PI, TAU, 18, SAND, 1.3 * u, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -4) * u, c + Vector2(8, -4) * u, c + Vector2(6, 8) * u, c + Vector2(-6, 8) * u]), Color("c88454"))
				for j in [-4, 0, 4]:
					draw_line(c + Vector2(j, -4) * u, c + Vector2(j * 0.77, 7) * u, Color("814b37"), u, true)
				for j in [-3, 5]:
					draw_line(c + Vector2(-8, j) * u, c + Vector2(8, j) * u, SAND, 1.65 * u, true)
			"coin":
				draw_circle(c, 10.0 * u, Color(0.62, 0.45, 0.12))
				draw_circle(c, 8.6 * u, Color(1.0, 0.82, 0.38))
				draw_arc(c, 6.2 * u, 0, TAU, 24, Color(0.78, 0.58, 0.18), 1.4 * u, true)
				draw_arc(c + Vector2(-2, -2) * u, 4.0 * u, PI * 1.05, PI * 1.6, 8, Color(1, 1, 1, 0.6), 1.4 * u, true)
			"oyster":
				var body := _oval(c + Vector2(0, 1) * u, Vector2(10, 7) * u)
				draw_colored_polygon(body, Color(0.47, 0.52, 0.54))
				draw_polyline(body + PackedVector2Array([body[0]]), Color(0.25, 0.28, 0.3), 1.2 * u, true)
				for k in 3:
					draw_arc(c + Vector2(-9, 1) * u, (5.0 + k * 3.5) * u, -0.7, 0.7, 10, Color(0.3, 0.33, 0.35), 1.1 * u, true)
			"meat":
				draw_colored_polygon(_oval(c + Vector2(0, 2) * u, Vector2(10, 6.5) * u), Color(0.36, 0.38, 0.4))
				draw_colored_polygon(_oval(c + Vector2(0, 1) * u, Vector2(7.5, 4.6) * u), Color(0.95, 0.82, 0.74))
				draw_circle(c + Vector2(-2.5, -0.5) * u, 1.6 * u, Color(1, 1, 1, 0.55))
			"pearl":
				draw_circle(c, 8.0 * u, Color(0.78, 0.76, 0.8))
				draw_circle(c + Vector2(-0.5, -0.5) * u, 7.0 * u, Color(0.96, 0.94, 0.92))
				draw_circle(c + Vector2(-2.5, -2.5) * u, 2.2 * u, Color(1, 1, 1, 0.9))
			"shell":
				var pts := PackedVector2Array([c + Vector2(0, 8) * u])
				for k in 9:
					var a := PI + PI * float(k) / 8.0
					pts.append(c + Vector2(cos(a) * 10.0, 3.0 + sin(a) * 10.0) * u)
				draw_colored_polygon(pts, Color(1.0, 0.8, 0.35))
				for k in 5:
					var a := PI + PI * (0.1 + 0.8 * float(k) / 4.0)
					draw_line(c + Vector2(0, 8) * u, c + Vector2(cos(a) * 9.0, 3.0 + sin(a) * 9.0) * u, Color(0.7, 0.5, 0.15), 1.1 * u, true)
			"crew":
				draw_circle(c + Vector2(0, -4) * u, 4.2 * u, Color(0.85, 0.66, 0.5))
				draw_colored_polygon(_oval(c + Vector2(0, 7) * u, Vector2(8, 6) * u), Color(0.93, 0.52, 0.31))
			"spark":
				var pts := PackedVector2Array()
				for k in 8:
					var a := TAU * float(k) / 8.0 - PI * 0.5
					var rr := (10.0 if k % 2 == 0 else 3.5) * u
					pts.append(c + Vector2(cos(a), sin(a)) * rr)
				draw_colored_polygon(pts, Color(1.0, 0.86, 0.4))

## The collector appears only at the bookends of a day.
static func creditor(px: float) -> TextureRect:
	var face := TextureRect.new()
	face.texture = load("res://art/creditor.svg")
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.custom_minimum_size = Vector2(px, px * 0.92)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return face

# ------------------------------------------------------------------ input glyphs
## A pad button drawn like the real thing.
static func glyph_icon(path: String, px := 34) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## The control for an action on the device in use: real pad art, or a wooden key tile.
static func input_icon(action: String, px := 34) -> Control:
	if Settings.pad_active and Settings.glyph(action) != "":
		return glyph_icon(Settings.glyph(action), px)
	var k := keycap(Settings.key(action))
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return k

## One button name ("RT", "E", "Start") as art or a key tile.
static func name_icon(name: String, px := 34) -> Control:
	var path := Settings.glyph_for_name(name) if Settings.pad_active else ""
	if path != "":
		return glyph_icon(path, px)
	var k := keycap(name)
	k.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return k

## A line of text where every "[name]" becomes a button icon.
class Hint extends HBoxContainer:
	var size_px := S
	var color := CREAM
	var chalk := false
	var icon_px := 34
	var _text := "~unset~"

	func _init(px := S, c := CREAM, on_view := false) -> void:
		size_px = px
		color = c
		chalk = on_view
		icon_px = int(px * 1.25)
		add_theme_constant_override("separation", 8)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		Settings.bindings_changed.connect(func() -> void: _rebuild(_text))

	func show_text(t: String, c := Color(0, 0, 0, 0)) -> void:
		if c.a > 0.0 and c != color:
			color = c
			_rebuild(t)
		elif t != _text:
			_rebuild(t)

	func _rebuild(t: String) -> void:
		_text = t
		for n in get_children():
			remove_child(n)
			n.queue_free()
		var rest := t
		while rest != "":
			var a := rest.find("[")
			var b := rest.find("]", a)
			if a < 0 or b < 0:
				_words(rest)
				break
			_words(rest.substr(0, a))
			add_child(UiKit.name_icon(rest.substr(a + 1, b - a - 1), icon_px))
			rest = rest.substr(b + 1)

	func _words(t: String) -> void:
		if t.strip_edges() == "":
			return
		var l := UiKit.label(t.strip_edges(), size_px, color)
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if chalk:
			l.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.05, 0.75))
			l.add_theme_constant_override("shadow_offset_y", 2)
			l.add_theme_constant_override("shadow_outline_size", 6)
		add_child(l)
