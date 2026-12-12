extends SceneTree
## Render at the Steam store and library aspect ratios directly. No stretched crops.
const DEST := "res://build/store/"
const SIZES := {
	"header": [920, 430], "small": [462, 174], "main": [1232, 706], "vertical": [748, 896],
	"library_capsule": [600, 900], "library_header": [920, 430], "library_hero": [3840, 1240],
	"library_logo": [1280, 320], "community_icon": [184, 184]
}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DEST))
	for id in SIZES:
		var dims: Array = SIZES[id]
		var w := int(dims[0])
		var h := int(dims[1])
		var art := _poster(id, w, h)
		var image := Image.new()
		var err := image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d">%s</svg>' % [w, h, art], 2.0)
		if err != OK:
			quit(1)
			return
		image.resize(w, h, Image.INTERPOLATE_LANCZOS)
		if image.save_png(DEST + id + ".png") != OK:
			quit(1)
			return
		print(id, " ", image.get_size())
	quit()

func _piece(path: String, x: float, y: float, scale: float) -> String:
	var svg := FileAccess.get_file_as_string("res://" + path + ".svg")
	var body := svg.substr(svg.find(">") + 1).split("</svg>")[0]
	return '<g transform="translate(%f %f) scale(%f)">%s</g>' % [x, y, scale, body]

func _poster(id: String, w: float, h: float) -> String:
	if id == "library_logo":
		return _piece("art/wordmark", 0, 0, 2.0)
	if id == "community_icon":
		return _piece("icon", 0, 0, w / 256)
	var portrait := h > w
	var hero := id == "library_hero"
	var width := w / h * 600.0
	var sky := """<defs><linearGradient id="dusk" x2="0%%" y2="100%%">
	<stop stop-color="#21364e"/><stop offset=".46" stop-color="#c5614b"/><stop offset=".71" stop-color="#ffc26b"/><stop offset="1" stop-color="#fd905e"/></linearGradient></defs>
	<rect width="2400" height="600" fill="url(#dusk)"/>
	<circle cx="%f" cy="328" r="141" fill="#ffdf8d"/>
	<path fill="#945456" d="M0 356L175 308L315 390L522 346L767 384L932 312L1178 398L1487 324L1800 382L2110 280V488H0Z"/>
	<path fill="#354758" d="M0 402L128 359L351 423L540 374L849 451L990 392L1245 423L1540 357L1900 412L2100 323V600H0Z"/>
	<path d="M0 420H2300V600H0Z" fill="#266374"/>
	<path d="M0 421H2240L560 443L270 435L76 459L0 446Z" fill="#639391"/>
	<path fill="#efad6b" d="M90 432H420L240 440Z M240 448H500L338 456Z M90 466H298L164 474Z M240 481H460L282 490Z M580 435H900L694 445Z"/>
	""" % (width * (0.32 if portrait else 0.59))
	var illustration := sky
	if not portrait:
		illustration += """<g transform="translate(72 247)">
			<path fill="#ffe6b0" d="M34 40H68L86 178H16Z"/>
			<path fill="#b44639" d="M31 66H71L75 94H27Z M23 125H79L83 153H19Z"/>
			<path fill="#213246" d="M18 41H84V56H18Z M18 8L51 -14L84 8Z"/>
			<path fill="#fff3be" d="M31 8H71V41H31Z"/>
			<path fill="#183141" d="M-70 167L30 147L127 165L190 192H-70Z"/></g>"""
	var size := width * 0.97 if portrait else minf(626.0, width * 0.49)
	var x := (width - size) * 0.5 if portrait else width - size * 0.98
	if hero:
		x = width * 0.49
	illustration += _piece("art/creditor", x, 555.0 - size * 440 / 480, size / 480)
	illustration += """<path fill="#102739" d="M0 485L162 498L287 478L398 509L529 480L749 506L1040 469L1252 494L1510 468L1960 512L2200 463V600H0Z"/>
	<path fill="#487d83" d="M0 497L160 513L56 517Z M224 538L433 525L350 541Z M598 536L822 521L720 540Z M870 559L1150 535L974 558Z M1240 541L1432 508L1364 535Z"/>"""
	var pearl := 176.0 if portrait else 252.0
	var px := width * 0.18 if portrait else x - 75
	illustration += '<g transform="translate(%f %f) rotate(-12) scale(%f)">%s</g>' % [px, 425 if portrait else 350, pearl / 256.0, _oyster()]
	if not hero:
		var title_w := width * (0.94 if portrait else (0.68 if id == "small" else 0.62))
		var tx := width * 0.03
		var ty := 55.0 if portrait else 114.0
		if id == "small":
			ty = 156.0
		illustration += '<g transform="rotate(-5 %f %f)">%s</g>' % [tx + title_w * 0.5, ty + title_w / 8, _piece("art/wordmark", tx, ty, title_w / 640.0)]
	return '<g transform="scale(%f)">%s</g>' % [h / 600.0, illustration]

func _oyster() -> String:
	var svg := FileAccess.get_file_as_string("res://icon.svg")
	return svg.substr(svg.find("<path")).split("</svg>")[0]
