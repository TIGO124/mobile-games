extends CanvasLayer
## The screen on top of the game: top bar, tank bar, weapon card, banners and the white panels.
## Same calm flat look as the web version: white cards, team blue, team red, coin gold.

signal start_pressed
signal upgrade_pressed(k: String)
signal resume_pressed
signal restart_pressed
signal home_pressed
signal next_pressed
signal mute_pressed
signal pause_pressed
signal update_pressed
signal shop_buy(id: String)
signal shop_pay(id: String)
signal sound_toggled
signal quality_set(q: String)
signal side_opened(id: String)

## the shop, in the order the player asked for. "tl" is the Google Play price,
## "p" the coin price kept while real payments are not live (-1: no coin price)
const SHOP := [
	{"id": "noads", "n": "Reklamsız", "d": "Oyunda reklam çıkmaz.", "p": -1, "tl": "54,99 TL"},
	{"id": "super", "n": "Süper asker", "d": "Minigunlı dev asker. Önüne mermi yağdırır.", "p": 300, "tl": "149,99 TL"},
	{"id": "heli", "n": "Helikopter", "d": "Havadan roket atar, tel ve mayına takılmaz.", "p": 900, "tl": "249,99 TL"},
	{"id": "tank", "n": "Tank", "d": "Ekibin arkasından top atar, alan hasarı verir.", "p": 1600, "tl": "399,49 TL"}]

const INK := Color("#243047")
const BLUE := Color("#3478f6")
const BLUE_D := Color("#2459c4")
const RED := Color("#e5483f")
const GOLD := Color("#f6b81c")
const GOLD_D := Color("#d99400")
const PAPER := Color("#ffffff")
const MUTE := Color("#6b7488")
const SOFT := Color("#f3f6fa")
const GREEN := Color("#2fb55a")
const GREEN_D := Color("#23893f")

var f_disp: Font
var f_body: Font
var f_bold: Font
var root: Control
var hud_top: HBoxContainer
var l_lvl: Label
var l_coin: Label
var prog: Control
var prog_v := 0.0
var boss_box: Control
var boss_v := 1.0
var l_hp: Label
var b_mute: Button
var b_pause: Button
var muted := false
var wpn_box: PanelContainer
var wpn_icon: Control
var wpn_id := "pistol"
var wpn_col := Color("#b8c2cc")
var l_wn: Label
var l_ws: Label
var l_hint: Label
var banner: VBoxContainer
var l_ban: Label
var l_ban2: Label
var ban_tw: Tween
var logo: VBoxContainer
var l_mlvl: Label
var panels := {}
var ups := {}
var b_upd: Button
var l_upd: Label
var l_wrew: Label
var l_lrew: Label
var l_wtitle: Label
var b_gear: Button
var b_shop: Button
var b_newver: Button
var shop_rows := {}
var l_shop_coin: Label
var l_shop_note: Label
var b_sound: Button
var q_btns := {}
var l_ver: Label
var l_unit: Label
var mode := "menu"
var top_in := 10.0
var bot_in := 12.0


func _ready() -> void:
	layer = 5
	f_disp = load("res://fonts/serit-display-400.woff2")
	var ext800: Font = load("res://fonts/nunito-latin-ext-800-normal.woff2")
	var ext900: Font = load("res://fonts/nunito-latin-ext-900-normal.woff2")
	var b800: FontFile = load("res://fonts/nunito-latin-800-normal.woff2")
	var b900: FontFile = load("res://fonts/nunito-latin-900-normal.woff2")
	b800.fallbacks = [ext800]
	b900.fallbacks = [ext900]
	f_body = b800
	f_bold = b900
	var th := Theme.new()
	th.default_font = f_body
	th.default_font_size = 16
	root = Control.new()
	root.theme = th
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_insets()
	_build_hud()
	_build_panels()
	set_mode("menu")


## phones with a notch or rounded corners: keep the bars inside the safe area
func _insets() -> void:
	var win := DisplayServer.window_get_size()
	var safe := DisplayServer.get_display_safe_area()
	var vis := get_viewport().get_visible_rect().size
	if win.y > 0 and safe.size.y > 0:
		var k := vis.y / float(win.y)
		top_in = maxf(10.0, safe.position.y * k + 6.0)
		bot_in = maxf(12.0, (win.y - safe.end.y) * k + 8.0)


# ---------- small builders ----------

func sbox(col: Color, radius: int, shadow: bool = true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	if shadow:
		s.shadow_color = Color(0.094, 0.157, 0.275, 0.16)
		s.shadow_size = 8
		s.shadow_offset = Vector2(0, 3)
	return s


func lab(text: String, font: Font, size: int, col: Color = INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func pill(child: Control, pad: int = 14) -> PanelContainer:
	var p := PanelContainer.new()
	var s := sbox(PAPER, 18)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(child)
	return p


## the drawn game icons (made from the ChatGPT pictures by tools/make_icons.py)
var _icons := {}


func ico(name: String) -> Texture2D:
	if not _icons.has(name):
		_icons[name] = load("res://assets/icons/game/%s.png" % name)
	return _icons[name]


func draw_ico(c: Control, name: String, r: Rect2) -> void:
	var t := ico(name)
	if t == null:
		return
	# keep the picture's shape inside the box
	var k := minf(r.size.x / t.get_width(), r.size.y / t.get_height())
	var sz := Vector2(t.get_width(), t.get_height()) * k
	c.draw_texture_rect(t, Rect2(r.position + (r.size - sz) / 2.0, sz), false)


func coin_icon(size: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(size, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func(): draw_ico(c, "coin", Rect2(0, 0, size, size)))
	return c


func button(text: String, kind: String = "blue", size: int = 25, h: int = 56) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, h)
	b.add_theme_font_override("font", f_disp)
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	style_button(b, kind)
	return b


func style_button(b: Button, kind: String) -> void:
	var bg := BLUE
	var edge := BLUE_D
	var fc := Color.WHITE
	if kind == "gold":
		bg = GOLD
		edge = GOLD_D
		fc = INK
	elif kind == "ghost":
		bg = SOFT
		edge = SOFT
		fc = INK
	elif kind == "green":
		bg = GREEN
		edge = GREEN_D
	for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
		var s := StyleBoxFlat.new()
		s.bg_color = bg
		s.set_corner_radius_all(16)
		s.anti_aliasing = true
		s.content_margin_left = 10
		s.content_margin_right = 10
		if kind != "ghost":
			s.border_width_bottom = 4 if st != "pressed" else 1
			s.border_color = edge
		if st == "pressed":
			s.content_margin_top = 3
			s.bg_color = bg.darkened(0.06)
		if st == "focus":
			s.draw_center = false
			s.border_width_bottom = 0
		b.add_theme_stylebox_override(st, s)
	for fcn in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		b.add_theme_color_override(fcn, fc)


func round_button(draw_fn: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(42, 42)
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var s := sbox(PAPER, 21)
		if st == "focus":
			s.draw_center = false
			s.shadow_size = 0
		b.add_theme_stylebox_override(st, s)
	var ic := Control.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.custom_minimum_size = Vector2(42, 42)
	b.add_child(ic)
	ic.draw.connect(draw_fn.bind(ic))
	return b


# ---------- HUD ----------

func _build_hud() -> void:
	hud_top = HBoxContainer.new()
	hud_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_top.add_theme_constant_override("separation", 8)
	root.add_child(hud_top)
	hud_top.anchor_right = 1.0
	hud_top.offset_left = 12
	hud_top.offset_right = -12
	hud_top.offset_top = top_in
	hud_top.offset_bottom = top_in + 38
	l_lvl = lab("Bölüm 1", f_disp, 19)
	hud_top.add_child(pill(l_lvl))
	prog = Control.new()
	prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prog.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prog.custom_minimum_size = Vector2(40, 14)
	prog.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prog.draw.connect(_draw_prog)
	hud_top.add_child(prog)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 6)
	ch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch.add_child(coin_icon(20))
	l_coin = lab("0", f_disp, 19)
	ch.add_child(l_coin)
	var cp := pill(ch, 12)
	hud_top.add_child(cp)

	boss_box = Control.new()
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(boss_box)
	boss_box.anchor_right = 1.0
	boss_box.offset_left = 12
	boss_box.offset_right = -64
	boss_box.offset_top = top_in + 50
	boss_box.offset_bottom = top_in + 76
	boss_box.draw.connect(_draw_boss)
	l_hp = lab("0", f_disp, 16, Color.WHITE)
	l_hp.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.3))
	l_hp.add_theme_constant_override("outline_size", 4)
	l_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_hp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	boss_box.add_child(l_hp)
	l_hp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	boss_box.visible = false

	b_mute = round_button(_draw_mute)
	b_pause = round_button(_draw_pause)
	for b in [b_mute, b_pause]:
		root.add_child(b)
		b.anchor_left = 1.0
		b.anchor_right = 1.0
		b.offset_left = -54
		b.offset_right = -12
		b.offset_top = top_in + 46
		b.offset_bottom = top_in + 88
	b_mute.pressed.connect(func(): mute_pressed.emit())
	b_pause.pressed.connect(func(): pause_pressed.emit())
	b_mute.visible = false

	# main menu: settings at the top right, the shop at the left middle
	b_gear = round_button(_draw_gear)
	root.add_child(b_gear)
	b_gear.anchor_left = 1.0
	b_gear.anchor_right = 1.0
	b_gear.offset_left = -54
	b_gear.offset_right = -12
	b_gear.offset_top = top_in - 2
	b_gear.offset_bottom = top_in + 40
	b_gear.pressed.connect(func(): open_side("settings"))
	b_newver = button("Yeni sürüm var", "green", 15, 34)
	root.add_child(b_newver)
	b_newver.anchor_left = 1.0
	b_newver.anchor_right = 1.0
	b_newver.offset_left = -170
	b_newver.offset_right = -12
	b_newver.offset_top = top_in + 46
	b_newver.offset_bottom = top_in + 80
	b_newver.visible = false
	b_newver.pressed.connect(func(): open_side("settings"))
	b_shop = Button.new()
	b_shop.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var sb := sbox(PAPER, 22)
		if st == "focus":
			sb.draw_center = false
			sb.shadow_size = 0
		if st == "pressed":
			sb.bg_color = SOFT
		b_shop.add_theme_stylebox_override(st, sb)
	root.add_child(b_shop)
	b_shop.anchor_top = 0.4
	b_shop.anchor_bottom = 0.4
	b_shop.offset_left = 12
	b_shop.offset_right = 96
	b_shop.offset_top = -44
	b_shop.offset_bottom = 50
	var sv := VBoxContainer.new()
	sv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sv.alignment = BoxContainer.ALIGNMENT_CENTER
	sv.add_theme_constant_override("separation", 0)
	b_shop.add_child(sv)
	sv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var si := Control.new()
	si.custom_minimum_size = Vector2(52, 52)
	si.mouse_filter = Control.MOUSE_FILTER_IGNORE
	si.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	si.draw.connect(_draw_shop.bind(si))
	sv.add_child(si)
	var sl := lab("Mağaza", f_disp, 16)
	sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sv.add_child(sl)
	b_shop.pressed.connect(func(): open_side("shop"))

	wpn_box = PanelContainer.new()
	var ws := sbox(PAPER, 16)
	ws.content_margin_left = 6
	ws.content_margin_right = 14
	ws.content_margin_top = 6
	ws.content_margin_bottom = 6
	wpn_box.add_theme_stylebox_override("panel", ws)
	wpn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wpn_box)
	wpn_box.anchor_top = 1.0
	wpn_box.anchor_bottom = 1.0
	wpn_box.offset_left = 12
	wpn_box.offset_bottom = -(bot_in + 4)
	wpn_box.offset_top = -(bot_in + 4 + 46)
	wpn_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var wh := HBoxContainer.new()
	wh.add_theme_constant_override("separation", 10)
	wh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wpn_box.add_child(wh)
	wpn_icon = Control.new()
	wpn_icon.custom_minimum_size = Vector2(64, 32)
	wpn_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wpn_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wpn_icon.draw.connect(_draw_wpn)
	wh.add_child(wpn_icon)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", 0)
	wv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wh.add_child(wv)
	l_wn = lab("Tabanca", f_disp, 18)
	l_ws = lab("", f_body, 12, MUTE)
	wv.add_child(l_wn)
	wv.add_child(l_ws)

	l_hint = lab("Sağa sola sürükle", f_disp, 24, Color.WHITE)
	l_hint.add_theme_color_override("font_outline_color", Color(0.094, 0.133, 0.227, 0.55))
	l_hint.add_theme_constant_override("outline_size", 8)
	l_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(l_hint)
	l_hint.anchor_top = 1.0
	l_hint.anchor_bottom = 1.0
	l_hint.anchor_right = 1.0
	l_hint.offset_top = -(bot_in + 110)
	l_hint.offset_bottom = -(bot_in + 74)

	banner = VBoxContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_constant_override("separation", 0)
	root.add_child(banner)
	banner.anchor_right = 1.0
	banner.anchor_top = 0.27
	banner.anchor_bottom = 0.27
	banner.offset_bottom = 90
	l_ban = lab("", f_disp, 40, Color.WHITE)
	l_ban2 = lab("", f_disp, 20, Color.WHITE)
	for l in [l_ban, l_ban2]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color(0.094, 0.133, 0.227, 0.5))
		l.add_theme_constant_override("outline_size", 10)
		banner.add_child(l)
	banner.modulate.a = 0.0

	logo = VBoxContainer.new()
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.add_theme_constant_override("separation", -10)
	root.add_child(logo)
	logo.anchor_right = 1.0
	logo.offset_top = top_in + 64
	logo.offset_bottom = top_in + 240
	var l1 := lab("Şerit", f_disp, 62)
	var l2 := lab("Ordusu", f_disp, 62, BLUE)
	for l in [l1, l2]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color.WHITE)
		l.add_theme_constant_override("outline_size", 12)
		logo.add_child(l)
	var lc := CenterContainer.new()
	lc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l_mlvl = lab("Bölüm 1", f_disp, 20)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 22)
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	logo.add_child(sp)
	lc.add_child(pill(l_mlvl, 16))
	logo.add_child(lc)


func _draw_prog() -> void:
	var r := Rect2(Vector2.ZERO, prog.size)
	prog.draw_style_box(sbox(Color(1, 1, 1, 0.85), 7), r)
	if prog_v > 0.01:
		prog.draw_style_box(sbox(BLUE, 7, false), Rect2(Vector2.ZERO, Vector2(maxf(14.0, prog.size.x * prog_v), prog.size.y)))
	prog.draw_circle(Vector2(prog.size.x - 7, prog.size.y / 2.0), 4.0, RED, true, -1.0, true)


func _draw_boss() -> void:
	var r := Rect2(Vector2.ZERO, boss_box.size)
	boss_box.draw_style_box(sbox(Color(1, 1, 1, 0.9), 13), r)
	if boss_v > 0.0:
		boss_box.draw_style_box(sbox(RED, 13, false), Rect2(Vector2.ZERO, Vector2(maxf(26.0, boss_box.size.x * boss_v), boss_box.size.y)))


func _draw_mute(c: Control) -> void:
	var o := Vector2(11, 11)
	c.draw_colored_polygon(PackedVector2Array([o + Vector2(0, 7), o + Vector2(4, 7), o + Vector2(9, 3), o + Vector2(9, 17), o + Vector2(4, 13), o + Vector2(0, 13)]), INK)
	if muted:
		c.draw_line(o + Vector2(12, 7), o + Vector2(18, 13), INK, 2.4, true)
		c.draw_line(o + Vector2(18, 7), o + Vector2(12, 13), INK, 2.4, true)
	else:
		c.draw_arc(o + Vector2(10, 10), 4.5, -0.9, 0.9, 10, INK, 2.2, true)
		c.draw_arc(o + Vector2(10, 10), 8.0, -0.9, 0.9, 12, INK, 2.2, true)


func _draw_pause(c: Control) -> void:
	var s := sbox(INK, 2, false)
	c.draw_style_box(s, Rect2(15, 13, 4.5, 16))
	c.draw_style_box(s, Rect2(23, 13, 4.5, 16))


func _draw_gear(c: Control) -> void:
	draw_ico(c, "gear", Rect2(4, 4, 34, 34))


func _draw_shop(c: Control) -> void:
	draw_ico(c, "shop", Rect2(Vector2.ZERO, c.size))


func draw_item(c: Control, id: String) -> void:
	c.draw_style_box(sbox(SOFT, 12, false), Rect2(Vector2.ZERO, c.size))
	var n := id if id == "noads" else "unit_" + id
	draw_ico(c, n, Rect2(Vector2(3, 3), c.size - Vector2(6, 6)))


func _draw_wpn() -> void:
	var c := wpn_icon
	c.draw_style_box(sbox(wpn_col, 7, false), Rect2(1, 1, 62, 30))
	draw_ico(c, wpn_id, Rect2(3, 1, 58, 30))


# ---------- panels ----------

func panel(id: String) -> VBoxContainer:
	var p := PanelContainer.new()
	var s := sbox(PAPER, 24)
	s.shadow_size = 14
	s.shadow_color = Color(0.094, 0.157, 0.275, 0.22)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 18
	s.content_margin_bottom = 14
	p.add_theme_stylebox_override("panel", s)
	root.add_child(p)
	p.anchor_left = 0.0
	p.anchor_right = 1.0
	p.anchor_top = 1.0
	p.anchor_bottom = 1.0
	p.offset_left = 12
	p.offset_right = -12
	p.offset_bottom = -bot_in
	p.offset_top = -bot_in - 10
	p.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	p.add_child(v)
	panels[id] = p
	p.visible = false
	return v


func reward_row() -> Array:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.add_child(coin_icon(34))
	var l := lab("+0", f_disp, 34)
	h.add_child(l)
	return [h, l]


func _build_panels() -> void:
	# main menu: three upgrades, play, update
	var m := panel("menu")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	m.add_child(row)
	for u in [["army", "Asker"], ["rate", "Güç"], ["inc", "Gelir"]]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 138)
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			var s := sbox(SOFT, 18, false)
			if st == "focus":
				s.draw_center = false
			if st == "pressed":
				s.bg_color = SOFT.darkened(0.05)
			b.add_theme_stylebox_override(st, s)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 2)
		b.add_child(v)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var ic := Control.new()
		ic.custom_minimum_size = Vector2(40, 40)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.draw.connect(_draw_up.bind(ic, u[0]))
		v.add_child(ic)
		var t := lab(u[1], f_body, 13, MUTE)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		var val := lab("6", f_disp, 24)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(val)
		var ph := HBoxContainer.new()
		ph.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ph.add_theme_constant_override("separation", 4)
		ph.add_child(coin_icon(16))
		var price := lab("25", f_disp, 16)
		ph.add_child(price)
		var pp := PanelContainer.new()
		var ps := sbox(PAPER, 12)
		ps.shadow_size = 2
		ps.shadow_offset = Vector2(0, 1)
		ps.content_margin_left = 6
		ps.content_margin_right = 10
		ps.content_margin_top = 3
		ps.content_margin_bottom = 3
		pp.add_theme_stylebox_override("panel", ps)
		pp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pp.add_child(ph)
		var pc := CenterContainer.new()
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pc.add_child(pp)
		v.add_child(pc)
		row.add_child(b)
		var k: String = u[0]
		b.pressed.connect(func(): upgrade_pressed.emit(k))
		ups[k] = {"b": b, "val": val, "price": price}
	l_unit = lab("", f_body, 14, MUTE)
	l_unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l_unit.visible = false
	m.add_child(l_unit)
	var bs := button("Oyna")
	bs.pressed.connect(func(): start_pressed.emit())
	m.add_child(bs)

	# settings: sound, picture quality, update, version
	var st := panel("settings")
	st.add_child(lab("Ayarlar", f_disp, 32))
	var r_s := HBoxContainer.new()
	r_s.add_theme_constant_override("separation", 10)
	var ls := lab("Ses", f_bold, 18)
	ls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r_s.add_child(ls)
	b_sound = button("Açık", "blue", 18, 42)
	b_sound.custom_minimum_size = Vector2(110, 42)
	b_sound.pressed.connect(func(): sound_toggled.emit())
	r_s.add_child(b_sound)
	st.add_child(r_s)
	var lq := lab("Görüntü", f_bold, 18)
	st.add_child(lq)
	var r_q := HBoxContainer.new()
	r_q.add_theme_constant_override("separation", 8)
	for q in [["auto", "Otomatik"], ["high", "Yüksek"], ["low", "Akıcı"]]:
		var qb := button(q[1], "ghost", 17, 40)
		qb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var qk: String = q[0]
		qb.pressed.connect(func(): quality_set.emit(qk))
		r_q.add_child(qb)
		q_btns[qk] = qb
	st.add_child(r_q)
	var ur := HBoxContainer.new()
	ur.add_theme_constant_override("separation", 10)
	b_upd = button("Güncelle", "ghost", 18, 42)
	b_upd.custom_minimum_size = Vector2(118, 42)
	b_upd.pressed.connect(func(): update_pressed.emit())
	ur.add_child(b_upd)
	l_upd = lab("", f_body, 13, MUTE)
	l_upd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_upd.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l_upd.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ur.add_child(l_upd)
	st.add_child(ur)
	l_ver = lab("", f_body, 12, MUTE)
	st.add_child(l_ver)
	var bc := button("Kapat")
	bc.pressed.connect(func(): open_side("menu"))
	st.add_child(bc)

	# shop: the whole screen, one card per item
	var sh := panel("shop")
	var shp: PanelContainer = panels["shop"]
	shp.anchor_top = 0.0
	shp.offset_top = top_in
	shp.offset_left = 0
	shp.offset_right = 0
	shp.offset_bottom = 0
	shp.grow_vertical = Control.GROW_DIRECTION_BOTH
	var shs := sbox(PAPER, 0, false)
	shs.content_margin_left = 16
	shs.content_margin_right = 16
	shs.content_margin_top = 10
	shs.content_margin_bottom = bot_in + 6
	shp.add_theme_stylebox_override("panel", shs)
	sh.add_theme_constant_override("separation", 10)
	var shh := HBoxContainer.new()
	shh.add_theme_constant_override("separation", 8)
	var lt := lab("Mağaza", f_disp, 36)
	lt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shh.add_child(lt)
	shh.add_child(coin_icon(24))
	l_shop_coin = lab("0", f_disp, 24)
	shh.add_child(l_shop_coin)
	sh.add_child(shh)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sh.add_child(sc)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	sc.add_child(list)
	for it in SHOP:
		var card := PanelContainer.new()
		var cs := sbox(SOFT, 18, false)
		cs.content_margin_left = 12
		cs.content_margin_right = 12
		cs.content_margin_top = 10
		cs.content_margin_bottom = 10
		card.add_theme_stylebox_override("panel", cs)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 12)
		var ic2 := Control.new()
		ic2.custom_minimum_size = Vector2(76, 76)
		ic2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var iid: String = it["id"]
		ic2.draw.connect(func(): draw_item(ic2, iid))
		row2.add_child(ic2)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_child(lab(it["n"], f_disp, 22))
		var dl := lab(it["d"], f_body, 13, MUTE)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(dl)
		row2.add_child(tv)
		cv.add_child(row2)
		var br2 := HBoxContainer.new()
		br2.add_theme_constant_override("separation", 8)
		var bpay := button(str(it["tl"]), "green", 19, 46)
		bpay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bpay.pressed.connect(func(): shop_pay.emit(iid))
		br2.add_child(bpay)
		var bcoin := button("", "gold", 17, 46)
		bcoin.custom_minimum_size = Vector2(128, 46)
		bcoin.pressed.connect(func(): shop_buy.emit(iid))
		bcoin.visible = int(it["p"]) > 0
		br2.add_child(bcoin)
		cv.add_child(br2)
		list.add_child(card)
		shop_rows[iid] = {"pay": bpay, "coin": bcoin}
	l_shop_note = lab("Ödemeler Google Play üzerinden yapılır.", f_body, 13, MUTE)
	l_shop_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l_shop_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sh.add_child(l_shop_note)
	var bc2 := button("Kapat")
	bc2.pressed.connect(func(): open_side("menu"))
	sh.add_child(bc2)

	# pause
	var p := panel("pause")
	p.add_child(lab("Mola", f_disp, 36))
	var br := button("Devam et")
	br.pressed.connect(func(): resume_pressed.emit())
	p.add_child(br)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	var bre := button("Baştan", "ghost", 21)
	var bho := button("Ana menü", "ghost", 21)
	bre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bho.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bre.pressed.connect(func(): restart_pressed.emit())
	bho.pressed.connect(func(): home_pressed.emit())
	r2.add_child(bre)
	r2.add_child(bho)
	p.add_child(r2)

	# win
	var w := panel("win")
	l_wtitle = lab("Tank yok edildi!", f_disp, 34)
	w.add_child(l_wtitle)
	var rw := reward_row()
	w.add_child(rw[0])
	l_wrew = rw[1]
	var bn := button("Devam")
	bn.pressed.connect(func(): next_pressed.emit())
	w.add_child(bn)

	# lose
	var lo := panel("lose")
	lo.add_child(lab("Manga düştü", f_disp, 36))
	var sub := lab("Kapıları vur, güçlü silahı kap, tel ve mayınlardan uzak dur.", f_body, 15, MUTE)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lo.add_child(sub)
	var rl := reward_row()
	lo.add_child(rl[0])
	l_lrew = rl[1]
	var bb := button("Yükselt ve tekrar dene", "blue", 23)
	bb.pressed.connect(func(): next_pressed.emit())
	lo.add_child(bb)


func _draw_up(c: Control, k: String) -> void:
	draw_ico(c, {"army": "army", "rate": "power", "inc": "income"}.get(k, "army"), Rect2(Vector2.ZERO, c.size))


# ---------- called by the game ----------

func set_mode(m: String) -> void:
	mode = m
	var play := m == "play"
	hud_top.visible = true
	if ban_tw:
		ban_tw.kill()
	banner.modulate.a = 0.0
	b_pause.visible = play
	logo.visible = m == "menu"
	b_gear.visible = m == "menu"
	b_shop.visible = m == "menu"
	if m != "menu":
		b_newver.visible = false
	(l_lvl.get_parent() as Control).visible = m != "menu"
	prog.visible = m != "menu"
	if not play:
		boss_box.visible = false
	if m == "menu" or m == "win" or m == "lose":
		l_hint.visible = false
		wpn_box.visible = false


func show_panel(id: String) -> void:
	for k in panels:
		var p: PanelContainer = panels[k]
		var on: bool = k == id
		if on and not p.visible:
			p.visible = true
			p.modulate.a = 0.0
			var tw := create_tween()
			tw.tween_property(p, "modulate:a", 1.0, 0.25)
		elif not on:
			p.visible = false


func set_level(n: int) -> void:
	l_lvl.text = "Bölüm " + str(n)
	l_mlvl.text = "Bölüm " + str(n)


func set_coins(n: int) -> void:
	l_coin.text = str(n)


func set_progress(p: float) -> void:
	if absf(p - prog_v) > 0.003:
		prog_v = p
		prog.queue_redraw()


func set_boss(on: bool, hp: int, frac: float) -> void:
	boss_box.visible = on
	if on:
		l_hp.text = str(hp)
		if absf(frac - boss_v) > 0.001:
			boss_v = frac
			boss_box.queue_redraw()


func set_muted(m: bool) -> void:
	muted = m
	for c in b_mute.get_children():
		(c as Control).queue_redraw()


func set_weapon(id: String, name: String, stat: String, col: Color) -> void:
	wpn_id = id
	wpn_col = col
	l_wn.text = name
	l_ws.text = stat
	wpn_icon.queue_redraw()


func show_weapon(on: bool) -> void:
	wpn_box.visible = on


func show_hint(on: bool) -> void:
	l_hint.visible = on
	l_hint.modulate.a = 1.0


func fade_hint(delay: float) -> void:
	if not l_hint.visible:
		return
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_property(l_hint, "modulate:a", 0.0, 0.5)


func show_banner(t: String, sub: String = "") -> void:
	l_ban.text = t
	l_ban2.text = sub
	l_ban2.visible = sub != ""
	if ban_tw:
		ban_tw.kill()
	banner.pivot_offset = Vector2(banner.size.x / 2.0, 30)
	banner.scale = Vector2(0.6, 0.6)
	banner.modulate.a = 0.0
	banner.position.y = get_viewport().get_visible_rect().size.y * 0.27
	ban_tw = create_tween()
	ban_tw.tween_property(banner, "modulate:a", 1.0, 0.18)
	ban_tw.parallel().tween_property(banner, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	ban_tw.tween_interval(0.9)
	ban_tw.tween_property(banner, "modulate:a", 0.0, 0.35)
	ban_tw.parallel().tween_property(banner, "position:y", banner.position.y - 24, 0.35)


func set_upgrade(k: String, val: String, price: int, can: bool) -> void:
	var u: Dictionary = ups[k]
	(u["val"] as Label).text = val
	(u["price"] as Label).text = str(price)
	var b: Button = u["b"]
	b.disabled = not can
	b.modulate.a = 1.0 if can else 0.5


func pop_upgrade(k: String) -> void:
	var b: Button = ups[k]["b"]
	b.pivot_offset = b.size / 2.0
	var tw := create_tween()
	tw.tween_property(b, "scale", Vector2(1.06, 1.06), 0.12)
	tw.tween_property(b, "scale", Vector2.ONE, 0.2)


func set_rewards(win: int, lose: int) -> void:
	l_wrew.text = "+" + str(win)
	l_lrew.text = "+" + str(lose)


func set_update(text_btn: String, msg: String, kind: String, enabled: bool) -> void:
	b_upd.text = text_btn
	style_button(b_upd, kind)
	b_upd.disabled = not enabled
	b_upd.modulate.a = 1.0 if enabled else 0.6
	l_upd.text = msg


func open_side(id: String) -> void:
	show_panel(id)
	b_shop.visible = id == "menu"
	logo.visible = id == "menu" or id == "settings"
	hud_top.visible = id != "shop"
	b_gear.visible = id == "menu"
	side_opened.emit(id)


func current_panel() -> String:
	for k in panels:
		if (panels[k] as Control).visible:
			return k
	return ""


func set_win_title(t: String) -> void:
	l_wtitle.text = t


func set_unit_line(t: String) -> void:
	l_unit.text = t
	l_unit.visible = t != ""


func set_new_version(on: bool) -> void:
	b_newver.visible = on and mode == "menu" and current_panel() == "menu"


func set_version(t: String) -> void:
	l_ver.text = t


func set_settings(sound_on: bool, q: String) -> void:
	b_sound.text = "Açık" if sound_on else "Kapalı"
	style_button(b_sound, "blue" if sound_on else "ghost")
	for k in q_btns:
		style_button(q_btns[k], "blue" if k == q else "ghost")


## state per item: "pay" (not owned, no coin price), "buy"/"cant" (not owned,
## coin price affordable or not), "owned", "picked", "done" (no-ads bought).
## prices: shop id -> price text from Google Play
func set_shop(coins: int, states: Dictionary, prices: Dictionary = {}) -> void:
	l_shop_coin.text = str(coins)
	for it in SHOP:
		var r: Dictionary = shop_rows[it["id"]]
		var bp: Button = r["pay"]
		var bc: Button = r["coin"]
		var st: String = states.get(it["id"], "pay")
		bp.disabled = false
		bc.visible = int(it["p"]) > 0 and st in ["buy", "cant"]
		match st:
			"pay", "buy", "cant":
				bp.text = str(prices.get(it["id"], it["tl"]))
				style_button(bp, "green")
				bc.text = str(it["p"]) + " altın"
				style_button(bc, "gold" if st == "buy" else "ghost")
			"owned":
				bp.text = "Seç"
				style_button(bp, "blue")
			"picked":
				bp.text = "Seçili"
				style_button(bp, "green")
			"done":
				bp.text = "Alındı"
				style_button(bp, "ghost")
				bp.disabled = true


func set_shop_note(t: String) -> void:
	l_shop_note.text = t
