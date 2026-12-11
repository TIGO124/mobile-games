extends Node3D
## Şerit Ordusu: a portrait crowd runner-shooter.
## Slide the blue squad left and right; shoot gates up, break weapon crates, dodge wire, mines and
## the spinning beam, then bring down the red tank at the end of the road.
## Built for phones: every crowd, every bullet and every spark is one MultiMesh, so the whole
## army is a handful of draw calls, and all models are simple painted shapes made in code.

const MeshB := preload("res://scripts/meshkit.gd")
const Levels := preload("res://scripts/levels.gd")
const UIScript := preload("res://scripts/ui.gd")
const SynthScript := preload("res://scripts/synth.gd")
const UpdaterScript := preload("res://scripts/updater.gd")

# ---------- constants ----------
const V := 5.8
const HALF := 4.2
const LANE := 2.75
const RANGE := 26.0
const BSPD := 44.0
const MAXS := 140
const MAXE := 160
const MAXBUL := 640
const MAXP := 260
const MAXF := 80
const BH := 1.5
const CW := 1.7
const HIP := 0.42
const AIMX := 3.05
const ROADLEN := 260.0
const Z0 := 20.0
const GA := PI * (3.0 - 2.2360679775)
const SAVE := "user://save.cfg"

## name, damage, shots/sec, pellets, spread, pierce, splash, tier, bullet colour
const W := [
	{"id": "pistol", "n": "Tabanca", "d": 1.0, "r": 3.0, "p": 1, "s": 0.02, "tier": 0, "c": 0xffa81f},
	{"id": "smg", "n": "Makineli", "d": 1.0, "r": 7.0, "p": 1, "s": 0.05, "tier": 1, "c": 0xff9a1a},
	{"id": "shotgun", "n": "Pompalı", "d": 1.4, "r": 1.7, "p": 5, "s": 0.16, "tier": 2, "c": 0xff8a14},
	{"id": "rifle", "n": "Piyade tüfeği", "d": 2.0, "r": 6.0, "p": 1, "s": 0.03, "tier": 3, "c": 0xffb21f},
	{"id": "sniper", "n": "Keskin nişancı", "d": 18.0, "r": 1.1, "p": 1, "s": 0.0, "pierce": true, "tier": 4, "c": 0x2fc8ff},
	{"id": "minigun", "n": "Minigun", "d": 1.6, "r": 16.0, "p": 1, "s": 0.07, "tier": 5, "c": 0xffc21a},
	{"id": "rocket", "n": "Roketatar", "d": 26.0, "r": 1.2, "p": 1, "s": 0.0, "splash": true, "tier": 6, "c": 0xff4a14},
	{"id": "plasma", "n": "Plazma tüfeği", "d": 4.0, "r": 9.0, "p": 1, "s": 0.02, "pierce": true, "tier": 7, "c": 0x1fd8ff}]
const TIERC := [0xb8c2cc, 0x5cc96b, 0x4aa8ff, 0x4aa8ff, 0x9b6bff, 0x9b6bff, 0xf6b81c, 0xf6b81c]
const SKY := Color("#c9dae7")

# ---------- save ----------
var S := {"level": 1, "coins": 0, "rate": 0, "army": 0, "inc": 0, "muted": false}

# ---------- nodes ----------
var cam: Camera3D
var sun: DirectionalLight3D
var lvl: Node3D
var ui
var snd
var upd
var levels = Levels.new()
var font_disp: Font

# ---------- shared look ----------
var mat_body: StandardMaterial3D
var mat_gun: StandardMaterial3D
var mat_shadow: StandardMaterial3D
var mat_glow: StandardMaterial3D
var mat_bullet: StandardMaterial3D
var mat_debris: StandardMaterial3D
var glow_tex: ImageTexture
var w_mesh := []
var crate_mesh: ArrayMesh
var band_mesh: ArrayMesh
var stripe_mesh: BoxMesh
var stripe_mats := []
var halo_tex: ImageTexture
var pole_mesh: ArrayMesh
var mine_mesh: ArrayMesh
var sign_mesh: ArrayMesh
var shell_mesh: ArrayMesh

# ---------- multimeshes: [MultiMesh, buffer, stride] ----------
var mm_sb := []
var mm_sl
var mm_sr
var mm_sg := []
var mm_eb := []
var mm_el
var mm_er
var mm_eg
var mm_sh
var mm_bul
var mm_fx
var mm_deb

# ---------- units (struct of arrays) ----------
var ox := PackedFloat32Array()
var oz := PackedFloat32Array()
var sp := PackedFloat32Array()
var ss := PackedFloat32Array()
var sk := PackedFloat32Array()
var ns := 0
var ex := PackedFloat32Array()
var ez := PackedFloat32Array()
var eh := PackedFloat32Array()
var ep := PackedFloat32Array()
var ea := PackedByteArray()
var ef := PackedFloat32Array()
var ne := 0
var ux := PackedFloat32Array()
var uz := PackedFloat32Array()
var ux0 := PackedFloat32Array()
var uz0 := PackedFloat32Array()
var usl := PackedFloat32Array()
var ud := PackedFloat32Array()
var ul := PackedFloat32Array()
var uc := PackedInt32Array()
var nu := 0
var qx := PackedFloat32Array()
var qy := PackedFloat32Array()
var qz := PackedFloat32Array()
var qvx := PackedFloat32Array()
var qvy := PackedFloat32Array()
var qvz := PackedFloat32Array()
var ql := PackedFloat32Array()
var qm := PackedFloat32Array()
var qs := PackedFloat32Array()
var qc := PackedColorArray()
var nq := 0
var fx_ := PackedFloat32Array()
var fy_ := PackedFloat32Array()
var fz_ := PackedFloat32Array()
var fvx := PackedFloat32Array()
var fvy := PackedFloat32Array()
var fvz := PackedFloat32Array()
var fl := PackedFloat32Array()
var fr := PackedFloat32Array()
var fc := PackedColorArray()
var nd := 0
## enemy z buckets for fast bullet hits
const NB := 72
var bhead := PackedInt32Array()
var bnext := PackedInt32Array()
var bz0 := 0.0

# ---------- game state ----------
var mode := "menu"
var level_n := 1
var time := 0.0
var L := {}
var sx := 0.0
var stx := 0.0
var sz := 0.0
var spd := V
var phase := "run"
var wpn: Dictionary = W[0]
var wpn_i := 0
var w_pierce := []
var w_splash := []
var w_col := []
var w_bs := []
var fire_acc := 0.0
var rr_i := 0
var dmg_mul := 1.0
var barrels := []
var gates := []
var obst := []
var tank := {}
var shells := []
var flyers := []
var reward := 0
var end_t := 0.0
var kills := 0
var shake := 0.0
var ai_lock := {"z": 1.0}
var auto := false
var keys_l := false
var keys_r := false
var drag_on := false
var drag_x := 0.0
var drag_t := 0.0
var px_w := 0.02
var crowd_s := 1.0
var blob_r := 0.3
var blob_ax := 1.0
var blob_az := 1.0
var cam_b := 0.0
var cam_k := 0.0
var cam_m := 1.0
var cam_x := 0.0
var cam_z := 0.0
var badge: Label3D
var last_badge := -1
var hud_coins := -1
var q_t := 0.0
var q_n := 0
var q_warm := 0.0
var q_step := 0
var step_us := 0
var step_n := 0


# =====================================================================
func _ready() -> void:
	_load()
	_clean()
	ox.resize(MAXS)
	oz.resize(MAXS)
	sp.resize(MAXS)
	ss.resize(MAXS)
	sk.resize(MAXS)
	ex.resize(MAXE)
	ez.resize(MAXE)
	eh.resize(MAXE)
	ep.resize(MAXE)
	ef.resize(MAXE)
	ea.resize(MAXE)
	ux.resize(MAXBUL)
	uz.resize(MAXBUL)
	ux0.resize(MAXBUL)
	uz0.resize(MAXBUL)
	usl.resize(MAXBUL)
	ud.resize(MAXBUL)
	ul.resize(MAXBUL)
	uc.resize(MAXBUL)
	qx.resize(MAXP)
	qy.resize(MAXP)
	qz.resize(MAXP)
	qvx.resize(MAXP)
	qvy.resize(MAXP)
	qvz.resize(MAXP)
	ql.resize(MAXP)
	qm.resize(MAXP)
	qs.resize(MAXP)
	qc.resize(MAXP)
	fx_.resize(MAXF)
	fy_.resize(MAXF)
	fz_.resize(MAXF)
	fvx.resize(MAXF)
	fvy.resize(MAXF)
	fvz.resize(MAXF)
	fl.resize(MAXF)
	fr.resize(MAXF)
	fc.resize(MAXF)
	bhead.resize(NB)
	bnext.resize(MAXE)
	font_disp = load("res://fonts/serit-display-400.woff2")
	for w in W:
		w_pierce.append(w.get("pierce", false))
		w_splash.append(w.get("splash", false))
		w_col.append(hexc(w["c"]).lerp(Color.WHITE, 0.45))
		w_bs.append(2.2 if w.get("splash", false) else (1.4 if w.get("pierce", false) else 1.1))

	_world()
	_kit()
	_static_world()
	_crowds()
	lvl = Node3D.new()
	add_child(lvl)
	badge = num_label(72, 0.011, Color("#3478f6"))
	add_child(badge)

	snd = SynthScript.new()
	add_child(snd)
	snd.muted = bool(S["muted"])
	upd = UpdaterScript.new()
	add_child(upd)
	ui = UIScript.new()
	add_child(ui)
	ui.start_pressed.connect(start)
	ui.upgrade_pressed.connect(_buy)
	ui.resume_pressed.connect(resume)
	ui.restart_pressed.connect(func(): start())
	ui.home_pressed.connect(to_menu)
	ui.next_pressed.connect(to_menu)
	ui.pause_pressed.connect(pause)
	ui.mute_pressed.connect(_toggle_mute)
	ui.update_pressed.connect(func():
		snd.play("ui")
		upd.press())
	upd.changed.connect(func(_s): _upd_view())
	ui.set_muted(bool(S["muted"]))
	_upd_view()
	if upd.on_phone():
		get_tree().create_timer(1.5).timeout.connect(func(): upd.check(true))

	get_viewport().size_changed.connect(_resize)
	_resize()
	to_menu()
	if "--test" in OS.get_cmdline_user_args():
		var t = load("res://tests/driver.gd").new()
		t.game = self
		add_child(t)


# ---------- save ----------
func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE) == OK:
		for k in S.keys():
			S[k] = cf.get_value("save", k, S[k])


func _clean() -> void:
	S["level"] = maxi(1, int(S["level"]))
	for k in ["coins", "rate", "army", "inc"]:
		S[k] = maxi(0, int(S[k]))
	S["muted"] = bool(S["muted"])


func save() -> void:
	var cf := ConfigFile.new()
	for k in S.keys():
		cf.set_value("save", k, S[k])
	cf.save(SAVE)


# =====================================================================
# ---------- small helpers ----------
static func hexc(h: int) -> Color:
	return Color8((h >> 16) & 255, (h >> 8) & 255, h & 255)


func vmat(rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.metallic = metal
	return m


func flat_mat(col: Color, alpha: bool = false, add: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if alpha or add:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


## a soft round spot: white centre fading out (for sparks, light pools and the halo under crates)
func radial_tex(size: int, inner: float, col: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := size / 2.0
	for y in range(size):
		for x in range(size):
			var d := Vector2(x + 0.5 - h, y + 0.5 - h).length() / h
			var a := clampf((1.0 - d) / (1.0 - inner), 0.0, 1.0) if d > inner else 1.0
			a = a * a * (3.0 - 2.0 * a)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, col.a * a))
	return ImageTexture.create_from_image(img)


func ring_tex(size: int, col: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var h := size / 2.0
	for y in range(size):
		for x in range(size):
			var d := Vector2(x + 0.5 - h, y + 0.5 - h).length() / h
			var a := 0.0
			if d < 0.86:
				a = 0.28
			if d >= 0.78 and d < 0.92:
				a = 1.0
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return ImageTexture.create_from_image(img)


func num_label(size: int, pix: float, outline: Color) -> Label3D:
	var l := Label3D.new()
	l.font = font_disp
	l.font_size = size
	l.pixel_size = pix
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 18
	l.outline_modulate = outline
	l.modulate = Color.WHITE
	l.no_depth_test = true
	l.render_priority = 4
	l.outline_render_priority = 3
	l.double_sided = true
	return l


func new_mm(mesh: Mesh, mat: Material, count: int, colors: bool) -> Array:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = colors
	m.mesh = mesh
	m.instance_count = count
	m.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-80, -30, -400), Vector3(160, 80, 480))
	add_child(mi)
	var stride := 16 if colors else 12
	var buf := PackedFloat32Array()
	buf.resize(count * stride)
	return [m, buf, stride]


func mm_flush(e: Array, n: int) -> void:
	var m: MultiMesh = e[0]
	if n > 0:
		m.buffer = e[1]
	m.visible_instance_count = n


## one instance transform: turn ry about y, tip rx about x around a hinge at height hy, uniform scale s
static func put(b: PackedFloat32Array, o: int, s: float, x: float, y: float, z: float, ca: float, sa: float, cb: float, sb: float, hy: float) -> void:
	b[o] = s * ca
	b[o + 1] = s * sa * sb
	b[o + 2] = s * sa * cb
	b[o + 3] = x - s * hy * sa * sb
	b[o + 4] = 0.0
	b[o + 5] = s * cb
	b[o + 6] = -s * sb
	b[o + 7] = y + s * hy * (1.0 - cb)
	b[o + 8] = -s * sa
	b[o + 9] = s * ca * sb
	b[o + 10] = s * ca * cb
	b[o + 11] = z - s * hy * ca * sb


static func put_col(b: PackedFloat32Array, o: int, c: Color) -> void:
	b[o + 12] = c.r
	b[o + 13] = c.g
	b[o + 14] = c.b
	b[o + 15] = c.a


# =====================================================================
# ---------- camera, light, sky ----------
func _world() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfe8f4")
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_light_color = SKY
	env.fog_density = 0.012
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.light_color = Color("#fff4e4")
	sun.light_energy = 0.95
	sun.shadow_enabled = false
	sun.rotation = Vector3(deg_to_rad(-52), deg_to_rad(-34), 0)
	add_child(sun)
	cam = Camera3D.new()
	cam.near = 0.5
	cam.far = 140.0
	cam.fov = 60.0
	add_child(cam)
	cam.current = true


func place_cam(fx: float, fz: float, k: float = 0.0, kc: float = 0.0) -> void:
	var h := 15.2 + 1.2 * k + 2.6 * kc
	var d := 9.2 + 2.6 * k + 1.2 * kc
	var ahead := 9.6 - 1.4 * k + 0.4 * kc
	var jx := (randf() - 0.5) * shake * 0.45
	var jy := (randf() - 0.5) * shake * 0.45
	cam.look_at_from_position(Vector3(fx * 0.3 + jx, h + jy, fz + d), Vector3(fx * 0.38 + jx * 0.5, 0, fz - ahead), Vector3.UP)


func _resize() -> void:
	var vs := get_viewport().get_visible_rect().size
	if vs.x <= 0 or vs.y <= 0:
		return
	var aspect := vs.x / vs.y
	var t := 5.2 / 17.6
	cam.fov = clampf(2.0 * atan(t / aspect) * 180.0 / PI, 44.0, 66.0)
	place_cam(0, 0)
	var a := cam.unproject_position(Vector3(-1, 0, 0))
	var b := cam.unproject_position(Vector3(1, 0, 0))
	px_w = 2.0 / maxf(1.0, absf(b.x - a.x))


# ---------- models ----------
func _gun(id: String) -> ArrayMesh:
	var g = MeshB.new()
	var GB := 0x4a5160
	var GD := 0x2c313c
	var WD := 0xb87a43
	var TN := 0xc9a467
	var LZ := Vector3(PI / 2, 0, 0)
	match id:
		"pistol":
			g.box(0.12, 0.14, 0.44, GB, Vector3(0, 0.1, -0.1))
			g.box(0.1, 0.26, 0.13, GD, Vector3(0, -0.06, 0.06), Vector3(0.26, 0, 0))
			g.box(0.124, 0.03, 0.3, 0xf6b81c, Vector3(0, 0.175, -0.12))
		"smg":
			g.box(0.15, 0.17, 0.56, GB, Vector3(0, 0.08, -0.1))
			g.cyl(0.04, 0.3, GD, Vector3(0, 0.09, -0.5), LZ, 8)
			g.box(0.08, 0.32, 0.1, GD, Vector3(0, -0.14, -0.12), Vector3(0.12, 0, 0))
			g.box(0.08, 0.12, 0.3, GD, Vector3(0, 0.05, 0.36))
			g.box(0.154, 0.035, 0.34, 0x5cc96b, Vector3(0, 0.17, -0.1))
		"shotgun":
			g.cyl(0.05, 1.0, GB, Vector3(0, 0.13, -0.5), LZ, 10)
			g.box(0.17, 0.12, 0.32, WD, Vector3(0, 0.03, -0.45))
			g.box(0.15, 0.18, 0.32, GD, Vector3(0, 0.09, 0.02))
			g.box(0.12, 0.2, 0.48, WD, Vector3(0, 0, 0.38), Vector3(-0.12, 0, 0))
			g.box(0.154, 0.035, 0.26, 0x4aa8ff, Vector3(0, 0.19, 0.02))
		"rifle":
			g.box(0.13, 0.18, 0.62, GB, Vector3(0, 0.08, -0.05))
			g.cyl(0.032, 0.5, GD, Vector3(0, 0.12, -0.62), LZ, 8)
			g.box(0.15, 0.14, 0.36, TN, Vector3(0, 0.1, -0.42))
			g.box(0.08, 0.24, 0.11, GD, Vector3(0, -0.12, -0.08), Vector3(0.25, 0, 0))
			g.box(0.1, 0.19, 0.36, TN, Vector3(0, 0.03, 0.44))
			g.box(0.07, 0.08, 0.18, 0x4aa8ff, Vector3(0, 0.22, -0.05))
		"sniper":
			g.cyl(0.03, 1.15, GB, Vector3(0, 0.12, -0.78), LZ, 8)
			g.box(0.12, 0.15, 0.52, GB, Vector3(0, 0.1, -0.05))
			g.cyl(0.055, 0.5, GD, Vector3(0, 0.29, -0.1), LZ, 10)
			g.cyl(0.058, 0.02, 0x6fe3ff, Vector3(0, 0.29, -0.36), LZ, 10)
			g.box(0.11, 0.24, 0.54, 0x9b6bff, Vector3(0, -0.02, 0.38), Vector3(-0.1, 0, 0))
		"minigun":
			g.cyl(0.12, 0.9, GB, Vector3(0, 0.12, -0.58), LZ, 12)
			g.cyl(0.14, 0.05, GD, Vector3(0, 0.12, -1.02), LZ, 12)
			g.cyl(0.17, 0.36, GD, Vector3(0, 0.12, -0.05), LZ, 12)
			g.cyl(0.176, 0.07, 0x9b6bff, Vector3(0, 0.12, -0.14), LZ, 12)
			g.box(0.22, 0.22, 0.27, 0x7a8a4a, Vector3(0.22, -0.07, 0.06))
		"rocket":
			g.cyl(0.13, 1.2, 0x6b7d48, Vector3(0, 0.16, -0.15), LZ, 12)
			g.cyl(0.135, 0.07, 0xf6b81c, Vector3(0, 0.16, -0.45), LZ, 12)
			g.cyl(0.135, 0.07, 0xf6b81c, Vector3(0, 0.16, 0.15), LZ, 12)
			g.cone(0.1, 0.3, 0xe5483f, Vector3(0, 0.16, -0.9), Vector3(-PI / 2, 0, 0), 10)
			g.box(0.08, 0.22, 0.1, GD, Vector3(0, -0.06, -0.02), Vector3(0.2, 0, 0))
		"plasma":
			g.box(0.19, 0.22, 0.72, 0xe9edf2, Vector3(0, 0.1, -0.1))
			g.cyl(0.05, 0.72, 0x35d0ff, Vector3(0, 0.25, -0.14), LZ, 8)
			g.box(0.11, 0.11, 0.42, GD, Vector3(0, 0.08, -0.62))
			g.torus(0.09, 0.022, 0x35d0ff, Vector3(0, 0.08, -0.62), LZ, 12, 4)
			g.box(0.12, 0.18, 0.34, 0xd5dbe3, Vector3(0, 0.05, 0.4))
	return g.build()


## a simple toy trooper: round body, round head, team helmet, dot eyes; body and legs apart so legs can swing
func _soldier(uni: int, belt: int, helm: int, brim: int, skin: int, angry: bool) -> ArrayMesh:
	var g = MeshB.new()
	g.box(0.42, 0.42, 0.3, uni, Vector3(0, 0.64, 0))
	g.box(0.44, 0.07, 0.32, belt, Vector3(0, 0.47, 0))
	g.sph(0.2, skin, Vector3(0, 1.0, 0), 14, 7)
	g.sph(0.03, 0x243047, Vector3(-0.072, 1.0, -0.188), 6, 3)
	g.sph(0.03, 0x243047, Vector3(0.072, 1.0, -0.188), 6, 3)
	if angry:
		g.box(0.09, 0.024, 0.03, 0x243047, Vector3(-0.075, 1.055, -0.18), Vector3(0, 0, -0.4))
		g.box(0.09, 0.024, 0.03, 0x243047, Vector3(0.075, 1.055, -0.18), Vector3(0, 0, 0.4))
	g.hemi(0.245, helm, Vector3(0, 1.04, 0.01), 14, Vector3(1, 0.9, 1.04))
	g.cyl(0.262, 0.045, brim, Vector3(0, 1.04, 0.01), Vector3.ZERO, 14)
	# arms reach forward to hold the gun
	g.caps(0.07, 0.42, uni, Vector3(0.22, 0.68, -0.14), Vector3(-1.2, 0, 0.15), 8)
	g.caps(0.07, 0.48, uni, Vector3(-0.15, 0.66, -0.22), Vector3(-1.3, 0, -0.6), 8)
	g.sph(0.062, brim, Vector3(0.12, 0.6, -0.31), 8, 4)
	g.sph(0.062, brim, Vector3(0.0, 0.63, -0.45), 8, 4)
	g.shade_y(0.36, 0.98, 0.8)
	return g.build()


func _leg(x: float, pants: int, boot: int) -> ArrayMesh:
	var g = MeshB.new()
	g.caps(0.09, 0.36, pants, Vector3(x, 0.29, 0), Vector3.ZERO, 8)
	g.box(0.16, 0.12, 0.25, boot, Vector3(x, 0.07, -0.03))
	g.shade_y(0.0, 0.46, 0.75)
	return g.build()


func _kit() -> void:
	mat_body = vmat(0.8)
	mat_gun = vmat(0.5, 0.1)
	glow_tex = radial_tex(64, 0.0, Color.WHITE)
	mat_shadow = flat_mat(Color(1, 1, 1, 1), true)
	mat_shadow.albedo_texture = radial_tex(48, 0.05, Color(0.08, 0.1, 0.16, 0.42))
	mat_glow = flat_mat(Color.WHITE, false, true)
	mat_glow.albedo_texture = glow_tex
	mat_glow.vertex_color_use_as_albedo = true
	mat_bullet = StandardMaterial3D.new()
	mat_bullet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_bullet.vertex_color_use_as_albedo = true
	mat_bullet.vertex_color_is_srgb = true
	mat_debris = vmat(0.7)
	for w in W:
		w_mesh.append(_gun(w["id"]))
	var c = MeshB.new()
	c.box(CW, BH, CW, 0xdc9a5a, Vector3(0, BH / 2.0, 0))
	c.shade_y(0.0, BH, 0.82)
	crate_mesh = c.build()
	var bd = MeshB.new()
	bd.box(CW + 0.06, 0.22, CW + 0.06, 0xb5763d, Vector3(0, BH - 0.08, 0))
	bd.box(CW + 0.06, 0.14, CW + 0.06, 0xb5763d, Vector3(0, 0.08, 0))
	band_mesh = bd.build()
	stripe_mesh = BoxMesh.new()
	stripe_mesh.size = Vector3(CW + 0.05, 0.2, CW + 0.05)
	for t in TIERC:
		var m := StandardMaterial3D.new()
		m.albedo_color = hexc(t)
		m.emission_enabled = true
		m.emission = hexc(t)
		m.emission_energy_multiplier = 0.25
		stripe_mats.append(m)
	halo_tex = radial_tex(64, 0.55, Color.WHITE)
	var p = MeshB.new()
	p.cyl(0.07, 2.3, 0xeef2f6, Vector3(0, 1.15, 0), Vector3.ZERO, 8, 0.08)
	p.box(0.3, 0.14, 0.3, 0x8a94a3, Vector3(0, 0.07, 0))
	p.sph(0.1, 0xeef2f6, Vector3(0, 2.32, 0), 8, 4)
	pole_mesh = p.build()
	var mi = MeshB.new()
	mi.cyl(0.27, 0.1, 0x5d6a45, Vector3(0, 0.05, 0), Vector3.ZERO, 14, 0.3)
	mi.cyl(0.2, 0.06, 0x4b5738, Vector3(0, 0.13, 0), Vector3.ZERO, 14, 0.22)
	mine_mesh = mi.build()
	var sg = MeshB.new()
	sg.cyl(0.045, 1.55, 0x6b737d, Vector3(0, 0.78, 0), Vector3.ZERO, 6, 0.05)
	# warning triangle: a flat three-sided cylinder facing the squad
	sg.cyl(0.52, 0.05, 0xf6b81c, Vector3(0, 1.66, 0.06), Vector3(PI / 2, 0, 0), 3)
	sg.box(0.08, 0.3, 0.02, 0x243047, Vector3(0, 1.72, 0.1))
	sg.box(0.08, 0.08, 0.02, 0x243047, Vector3(0, 1.5, 0.1))
	sign_mesh = sg.build()
	var sh = MeshB.new()
	sh.sph(0.22, 0x2a2d33, Vector3.ZERO, 10, 5)
	shell_mesh = sh.build()


# ---------- static world: a road bridge over a snowy valley ----------
func _static_world() -> void:
	var img := Image.create(64, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color("#5d646f"))
	img.fill_rect(Rect2i(2, 0, 2, 256), Color("#eef2f6"))
	img.fill_rect(Rect2i(60, 0, 2, 256), Color("#eef2f6"))
	for xx in [21, 42]:
		img.fill_rect(Rect2i(xx - 1, 8, 2, 60), Color(0.93, 0.95, 0.965))
		img.fill_rect(Rect2i(xx - 1, 136, 2, 60), Color(0.93, 0.95, 0.965))
	img.generate_mipmaps()
	var rt := ImageTexture.create_from_image(img)
	var rm := StandardMaterial3D.new()
	rm.albedo_texture = rt
	rm.uv1_scale = Vector3(1, ROADLEN / 24.0, 1)
	rm.roughness = 0.9
	var road := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALF * 2 + 0.5, ROADLEN)
	road.mesh = pm
	road.material_override = rm
	road.position = Vector3(0, 0, Z0 - ROADLEN / 2.0)
	add_child(road)
	var w = MeshB.new()
	w.box(HALF * 2 + 1.4, 1.3, ROADLEN, 0x9aa3ad, Vector3(0, -0.66, Z0 - ROADLEN / 2.0))
	for s in [-1.0, 1.0]:
		w.box(0.5, 0.22, ROADLEN, 0xc5ccd4, Vector3(s * (HALF + 0.45), 0.11, Z0 - ROADLEN / 2.0))
		w.box(0.1, 0.26, ROADLEN, 0xc3cad3, Vector3(s * (HALF + 0.5), 0.78, Z0 - ROADLEN / 2.0))
	var z := Z0 - 8.0
	while z > Z0 - ROADLEN:
		w.box(HALF * 2 - 1.0, 9.0, 1.6, 0x8e98a3, Vector3(0, -5.8, z))
		z -= 24.0
	# snowy valley floor
	w.box(130.0, 0.2, ROADLEN + 60.0, 0xeef3f8, Vector3(0, -7.1, Z0 - ROADLEN / 2.0))
	var wm := MeshInstance3D.new()
	wm.mesh = w.build()
	wm.material_override = mat_body
	add_child(wm)
	# rail posts and street lamps
	var pg = MeshB.new()
	pg.box(0.16, 0.8, 0.16, 0x7d8590, Vector3(0, 0.5, 0))
	var posts := []
	for s in [-1.0, 1.0]:
		z = Z0
		while z > Z0 - ROADLEN:
			posts.append(Transform3D(Basis(), Vector3(s * (HALF + 0.62), 0, z)))
			z -= 2.2
	_static_mm(pg.build(), posts)
	var lg = MeshB.new()
	lg.cyl(0.06, 3.8, 0x8a94a3, Vector3(0, 1.9, 0), Vector3.ZERO, 6, 0.07)
	lg.cyl(0.045, 1.1, 0x8a94a3, Vector3(-0.5, 3.75, 0), Vector3(0, 0, PI / 2), 6)
	lg.box(0.5, 0.12, 0.26, 0x6b7383, Vector3(-1.05, 3.72, 0))
	lg.box(0.42, 0.04, 0.18, 0xfff1cc, Vector3(-1.05, 3.65, 0))
	var lamps := []
	var k := 0
	z = Z0 - 6.0
	while z > Z0 - ROADLEN:
		var sd := -1.0 if k % 2 else 1.0
		lamps.append(Transform3D(Basis(Vector3.UP, 0.0 if sd > 0 else PI), Vector3(sd * (HALF + 0.78), 0, z)))
		k += 1
		z -= 18.0
	_static_mm(lg.build(), lamps)
	# snowy fir trees down in the valley
	var tg = MeshB.new()
	tg.cyl(0.2, 1.0, 0x7a5a42, Vector3(0, 0.5, 0), Vector3.ZERO, 6, 0.24)
	tg.cone(1.45, 2.3, 0x4f8a6c, Vector3(0, 2.0, 0), Vector3.ZERO, 8)
	tg.cone(1.05, 2.0, 0x5b9a79, Vector3(0, 3.3, 0), Vector3.ZERO, 8)
	tg.cone(0.5, 0.8, 0xf3f6f9, Vector3(0, 4.15, 0), Vector3.ZERO, 8)
	var trees := []
	levels.seed_v = 7
	var on_phone := OS.get_name() == "Android"
	for i in range(110 if on_phone else 200):
		var sd := -1.0 if levels.sr() < 0.5 else 1.0
		var x := sd * (9.0 + levels.sr() * 30.0)
		var tz := Z0 + 10.0 - levels.sr() * (ROADLEN + 30.0)
		var f := 0.9 + levels.sr() * 1.1
		var b := Basis(Vector3.UP, levels.sr() * 6.0).scaled(Vector3(f, f * (0.9 + levels.sr() * 0.4), f))
		trees.append(Transform3D(b, Vector3(x, -7.0, tz)))
	_static_mm(tg.build(), trees)
	# far snowy hills
	var mg = MeshB.new()
	for i in range(14):
		var sd := 1.0 if i % 2 else -1.0
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 16.0 * (1.0 + levels.sr())
		cm.height = 20.0 * (0.8 + levels.sr() * 0.9)
		cm.radial_segments = 7
		cm.rings = 1
		mg.add(cm, 0xdfe7ef, Vector3(sd * (40.0 + levels.sr() * 25.0), -2.0 + cm.height / 2.0 - 10.0, Z0 - 40.0 - i * 20.0 - levels.sr() * 10.0), Vector3(0, levels.sr() * 3.0, 0))
	var mgi := MeshInstance3D.new()
	mgi.mesh = mg.build()
	mgi.material_override = mat_body
	add_child(mgi)


func _static_mm(mesh: Mesh, xfs: Array) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = xfs.size()
	for i in range(xfs.size()):
		m.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.material_override = mat_body
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------- instanced crowds, bullets and effects ----------
func _crowds() -> void:
	var skins := [0xf1c39b, 0xd9a272, 0xa86d48]
	for sk_ in skins:
		mm_sb.append(new_mm(_soldier(0x3478f6, 0x2459c4, 0x1f50b8, 0x183f8f, sk_, false), mat_body, MAXS / 3 + 2, false))
	mm_sl = new_mm(_leg(-0.11, 0x2b3f78, 0x2a3142), mat_body, MAXS, false)
	mm_sr = new_mm(_leg(0.11, 0x2b3f78, 0x2a3142), mat_body, MAXS, false)
	for i in range(W.size()):
		mm_sg.append(new_mm(w_mesh[i], mat_gun, MAXS, false))
	for sk_ in [0xf1c39b, 0xd9a272]:
		mm_eb.append(new_mm(_soldier(0xe5483f, 0xb3322b, 0x3a3f4b, 0x2d313b, sk_, true), mat_body, MAXE / 2 + 2, false))
	mm_el = new_mm(_leg(-0.11, 0x6a2a2a, 0x2a2d35), mat_body, MAXE, false)
	mm_er = new_mm(_leg(0.11, 0x6a2a2a, 0x2a2d35), mat_body, MAXE, false)
	mm_eg = new_mm(w_mesh[3], mat_gun, MAXE, false)
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.75)
	q.orientation = PlaneMesh.FACE_Y
	mm_sh = new_mm(q, mat_shadow, MAXS + MAXE, false)
	# the bullet itself: a small brass round with a bright tip, flying nose first along -z
	var bg = MeshB.new()
	bg.cyl(0.07, 0.3, 0xffe39a, Vector3(0, 0, 0.06), Vector3(PI / 2, 0, 0), 6)
	bg.cone(0.07, 0.16, 0xffffff, Vector3(0, 0, -0.17), Vector3(-PI / 2, 0, 0), 6)
	mm_bul = new_mm(bg.build(), mat_bullet, MAXBUL, true)
	var fq := QuadMesh.new()
	fq.size = Vector2(1, 1)
	mm_fx = new_mm(fq, mat_glow, MAXP, true)
	var db := BoxMesh.new()
	db.size = Vector3(0.22, 0.12, 0.3)
	mm_deb = new_mm(db, mat_debris, MAXF, true)


# =====================================================================
# ---------- effects ----------
func glow(x: float, y: float, z: float, h: int, size: float, life: float, vx: float = 0.0, vy: float = 0.0, vz: float = 0.0) -> void:
	if nq >= MAXP:
		return
	var i := nq
	nq += 1
	qx[i] = x
	qy[i] = y
	qz[i] = z
	qvx[i] = vx
	qvy[i] = vy
	qvz[i] = vz
	ql[i] = life
	qm[i] = life
	qs[i] = size
	qc[i] = hexc(h)


func burst(x: float, y: float, z: float, h: int, n: int, spd_: float, size: float, life: float) -> void:
	for k in range(n):
		glow(x, y, z, h, size * randf_range(0.6, 1.2), life * randf_range(0.6, 1.2), randf_range(-spd_, spd_), randf_range(0, spd_ * 1.2), randf_range(-spd_, spd_))


func chunks(x: float, y: float, z: float, hs: Array, n: int, spd_: float) -> void:
	for k in range(n):
		if nd >= MAXF:
			return
		var i := nd
		nd += 1
		fx_[i] = x + randf_range(-0.3, 0.3)
		fy_[i] = y + randf_range(0, 0.4)
		fz_[i] = z + randf_range(-0.3, 0.3)
		fvx[i] = randf_range(-spd_, spd_)
		fvy[i] = randf_range(spd_ * 0.8, spd_ * 1.8)
		fvz[i] = randf_range(-spd_, spd_)
		fl[i] = randf_range(0.9, 1.4)
		fr[i] = randf_range(0, 6)
		fc[i] = hexc(hs[randi() % hs.size()])


# ---------- units ----------
func add_soldier(x: float, z: float, pop: bool) -> bool:
	if ns >= MAXS:
		return false
	ox[ns] = x
	oz[ns] = z
	sp[ns] = randf() * 6.3
	ss[ns] = 0.0 if pop else 1.0
	sk[ns] = 0.0
	ns += 1
	return true


func rem_soldier(i: int) -> void:
	var wx := sx + ox[i]
	var wz := sz + oz[i]
	chunks(wx, 0.5, wz, [0x2f7cf2, 0x1e58c4, 0xf3c49e], 2, 2.4)
	burst(wx, 0.6, wz, 0xffffff, 2, 1.2, 0.5, 0.25)
	ns -= 1
	ox[i] = ox[ns]
	oz[i] = oz[ns]
	sp[i] = sp[ns]
	ss[i] = ss[ns]
	sk[i] = sk[ns]


func add_enemy(x: float, z: float, hp: float, active: bool) -> void:
	if ne >= MAXE:
		return
	ex[ne] = x
	ez[ne] = z
	eh[ne] = hp
	ep[ne] = randf() * 6.3
	ea[ne] = 1 if active else 0
	ef[ne] = 0.0
	ne += 1


func rem_enemy(j: int, kill: bool) -> void:
	if kill:
		chunks(ex[j], 0.5, ez[j], [0xdc3a31, 0xa8241f, 0xf3c49e], 2, 2.4)
		burst(ex[j], 0.6, ez[j], 0xff7b5c, 3, 1.4, 0.6, 0.3)
		snd.play("edie", 0.05)
	ne -= 1
	ex[j] = ex[ne]
	ez[j] = ez[ne]
	eh[j] = eh[ne]
	ep[j] = ep[ne]
	ea[j] = ea[ne]
	ef[j] = ef[ne]


## the crowd is a tight round blob that fills from the middle out (sunflower order); very big crowds shrink a little
func shape_crowd() -> void:
	crowd_s = 1.0 - 0.24 * clampf((ns - 20) / 100.0, 0.0, 1.0)
	var r := 0.285 * crowd_s * sqrt(maxf(1.0, ns))
	var wm := 1.85 + 0.35 * clampf((ns - 40) / 80.0, 0.0, 1.0)
	blob_r = r
	blob_ax = wm / r if r > wm else 1.0
	blob_az = r / wm if r > wm else 1.0


func blob_d() -> float:
	return blob_r * blob_az


func slot_x(i: int) -> float:
	return cos(i * GA) * 0.285 * crowd_s * sqrt(i + 0.5) * blob_ax


func slot_z(i: int) -> float:
	return (blob_r + sin(i * GA) * 0.285 * crowd_s * sqrt(i + 0.5)) * blob_az


func SX(i: int) -> float:
	return clampf(sx + ox[i], -HALF + 0.3, HALF - 0.3)


func dps(w: Dictionary) -> float:
	return float(w["d"]) * float(w["r"]) * float(w["p"])


func total_dps() -> float:
	return ns * dps(wpn) * dmg_mul


func gate_step() -> float:
	return 5.0 * float(L["m"])


func inc_mul() -> float:
	return 1.0 + 0.25 * int(S["inc"])


# =====================================================================
# ---------- level objects ----------
func gate_text(s: Dictionary) -> void:
	var v: int = s["v"]
	var t := ""
	if s["mul"]:
		t = "×" + str(v)
	else:
		t = ("+" if v > 0 else ("−" if v < 0 else "")) + str(absi(v))
	var good: bool = s["mul"] or v > 0
	(s["lab"] as Label3D).text = t
	var c := Color("#3478f6") if good else Color("#e5483f")
	(s["pmat"] as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, 0.8)
	(s["gmat"] as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, 0.3)


func make_gate_side(x: float, z: float, v: int, mul: bool) -> Dictionary:
	var g := Node3D.new()
	g.position = Vector3(x, 0, z)
	lvl.add_child(g)
	var f := Node3D.new()
	f.position = Vector3(0, 1.55, 0)
	f.rotation = Vector3(-0.28, 0, 0)
	g.add_child(f)
	var pn := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(3.95, 1.55)
	pn.mesh = q
	var pmat := flat_mat(Color(0.2, 0.47, 0.96, 0.8), true)
	pmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pn.material_override = pmat
	f.add_child(pn)
	for yy in [-0.82, 0.82]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.95, 0.13, 0.14)
		bar.mesh = bm
		bar.material_override = flat_mat(Color(1, 1, 1, 0.95), true)
		bar.position = Vector3(0, yy, 0)
		f.add_child(bar)
	var lab := Label3D.new()
	lab.font = font_disp
	lab.font_size = 110
	lab.pixel_size = 0.0095
	lab.outline_size = 0
	lab.position = Vector3(0, -0.02, 0.03)
	lab.render_priority = 2
	lab.double_sided = true
	f.add_child(lab)
	var gl := MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = Vector2(3.8, 2.6)
	gq.orientation = PlaneMesh.FACE_Y
	gl.mesh = gq
	var gmat := flat_mat(Color(0.2, 0.47, 0.96, 0.3), false, true)
	gmat.albedo_texture = glow_tex
	gl.material_override = gmat
	gl.position = Vector3(0, 0.03, 0.35)
	g.add_child(gl)
	var s := {"v": v, "v0": v, "mul": mul, "charge": 0.0, "g": g, "f": f, "lab": lab, "pmat": pmat, "gmat": gmat, "flash": 0.0}
	gate_text(s)
	return s


func make_barrel(x: float, z: float, wi: int, hp: int) -> Dictionary:
	var w: Dictionary = W[wi]
	var g := Node3D.new()
	g.position = Vector3(x, 0, z)
	lvl.add_child(g)
	var body := Node3D.new()
	g.add_child(body)
	var cm := MeshInstance3D.new()
	cm.mesh = crate_mesh
	var mat := vmat(0.8)
	mat.emission_enabled = true
	mat.emission = Color.BLACK
	cm.material_override = mat
	body.add_child(cm)
	var bm := MeshInstance3D.new()
	bm.mesh = band_mesh
	bm.material_override = mat_body
	body.add_child(bm)
	var st := MeshInstance3D.new()
	st.mesh = stripe_mesh
	st.material_override = stripe_mats[w["tier"]]
	st.position = Vector3(0, 0.72, 0)
	body.add_child(st)
	var gun := MeshInstance3D.new()
	gun.mesh = w_mesh[wi]
	gun.material_override = mat_gun
	gun.scale = Vector3(2, 2, 2)
	gun.position = Vector3(0, BH + 1.0, 0)
	g.add_child(gun)
	var ring := MeshInstance3D.new()
	var rq := QuadMesh.new()
	rq.size = Vector2(2.7, 2.7)
	rq.orientation = PlaneMesh.FACE_Y
	ring.mesh = rq
	var tc := hexc(TIERC[w["tier"]])
	var rmat := flat_mat(Color(tc.r, tc.g, tc.b, 0.5), true)
	rmat.albedo_texture = halo_tex
	ring.material_override = rmat
	ring.position = Vector3(0, 0.03, 0)
	g.add_child(ring)
	var lb := num_label(96, 0.0105, Color(0.141, 0.188, 0.278, 0.92))
	lb.text = str(hp)
	lb.position = Vector3(0, 0.8, CW / 2.0 + 0.42)
	g.add_child(lb)
	return {"x": x, "z": z, "wi": wi, "w": w, "hp": float(hp), "max": float(hp), "alive": true, "g": g, "body": body, "mat": mat,
		"gun": gun, "ring": ring, "rmat": rmat, "lb": lb, "flash": 0.0, "shake": 0.0, "shown": hp, "spin": randf() * 6.0, "met": false, "ring_t": 0.0}


func make_tank(z: float) -> Dictionary:
	var g := Node3D.new()
	g.position = Vector3(0, 0, z)
	lvl.add_child(g)
	var hull := Node3D.new()
	hull.scale = Vector3(1.2, 1.2, 1.2)
	g.add_child(hull)
	var mat := vmat(0.7)
	mat.emission_enabled = true
	mat.emission = Color.BLACK
	var RD := 0xe5483f
	var RK := 0xb3322b
	var GR := 0x343945
	var WH := 0x5d6575
	var hb = MeshB.new()
	hb.box(2.5, 0.7, 4.3, RK, Vector3(0, 0.78, 0))
	hb.box(2.9, 0.46, 3.6, RD, Vector3(0, 1.28, -0.2))
	for s in [-1.0, 1.0]:
		hb.box(0.78, 0.82, 4.7, GR, Vector3(s * 1.56, 0.5, 0))
		for k in range(4):
			hb.cyl(0.3, 0.2, WH, Vector3(s * 1.98, 0.42, -1.5 + k), Vector3(0, 0, PI / 2), 12)
	var hm := MeshInstance3D.new()
	hm.mesh = hb.build()
	hm.material_override = mat
	hull.add_child(hm)
	var tur := Node3D.new()
	tur.position = Vector3(0, 1.5, -0.25)
	hull.add_child(tur)
	var tb = MeshB.new()
	tb.cyl(1.05, 0.62, RD, Vector3(0, 0.31, 0), Vector3.ZERO, 16, 1.2)
	tb.cyl(0.9, 0.18, RK, Vector3(0, 0.7, 0.05), Vector3.ZERO, 16, 1.05)
	tb.cyl(0.15, 2.9, GR, Vector3(0, 0.38, -2.4), Vector3(PI / 2, 0, 0), 10)
	tb.cyl(0.22, 0.4, GR, Vector3(0, 0.38, -3.85), Vector3(PI / 2, 0, 0), 10)
	var tm := MeshInstance3D.new()
	tm.mesh = tb.build()
	tm.material_override = mat
	tur.add_child(tm)
	var lb := num_label(110, 0.013, Color(0.141, 0.188, 0.278, 0.92))
	lb.position = Vector3(0, 5.2, 0)
	g.add_child(lb)
	return {"g": g, "hull": hull, "tur": tur, "lb": lb, "mat": mat}


func make_wire(x: float, z: float, w: float) -> void:
	var g = MeshB.new()
	var n := maxi(2, int(round(w / 1.4))) + 1
	for k in range(n):
		var px := -w / 2.0 + 0.2 + (w - 0.4) * k / float(n - 1)
		g.cyl(0.055, 1.3, 0x8a6240, Vector3(px, 0.52, 0), Vector3(0.8, 0, 0), 6)
		g.cyl(0.055, 1.3, 0x8a6240, Vector3(px, 0.52, 0), Vector3(-0.8, 0, 0), 6)
	for s in [-1.0, 1.0]:
		g.box(0.12, 0.5, 0.12, 0xe5483f, Vector3(s * (w / 2.0 + 0.1), 0.25, 0))
		g.box(0.12, 0.5, 0.12, 0xf3f5f8, Vector3(s * (w / 2.0 + 0.1), 0.75, 0))
	# the coil: thin loops side by side
	var turns := maxi(6, int(round(w / 0.24)))
	for k in range(turns):
		var px := -w / 2.0 + (k + 0.5) * w / turns
		g.torus(0.36, 0.02, 0xb9c1cc, Vector3(px, 0.55, 0), Vector3(0, 0, PI / 2 + 0.25), 10, 3)
	var mi := MeshInstance3D.new()
	mi.mesh = g.build()
	mi.material_override = mat_gun
	mi.position = Vector3(x, 0, z)
	lvl.add_child(mi)


func make_mine(x: float, z: float) -> Dictionary:
	var g := Node3D.new()
	g.position = Vector3(x, 0, z)
	lvl.add_child(g)
	var d := MeshInstance3D.new()
	var dq := QuadMesh.new()
	dq.size = Vector2(1.15, 1.15)
	dq.orientation = PlaneMesh.FACE_Y
	d.mesh = dq
	d.material_override = mat_shadow
	d.position = Vector3(0, 0.013, 0)
	g.add_child(d)
	var m := MeshInstance3D.new()
	m.mesh = mine_mesh
	m.material_override = mat_gun
	m.rotation = Vector3(0, randf() * 3.0, 0)
	g.add_child(m)
	var lamp := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	sm.radial_segments = 8
	sm.rings = 4
	lamp.mesh = sm
	lamp.material_override = flat_mat(Color("#ff2a1a"))
	lamp.position = Vector3(0, 0.16, 0)
	g.add_child(lamp)
	return {"x": x, "z": z, "alive": true, "m": m, "lamp": lamp, "d": d, "ph": randf() * 6.0}


func make_spinner(x: float, z: float, l: float, a: float) -> Node3D:
	var g := Node3D.new()
	g.position = Vector3(x, 0, z)
	lvl.add_child(g)
	var b = MeshB.new()
	b.cyl(0.55, 0.14, 0x4a5160, Vector3(0, 0.07, 0), Vector3.ZERO, 16, 0.6)
	b.cyl(0.2, 0.98, 0x6b7383, Vector3(0, 0.62, 0), Vector3.ZERO, 10, 0.26)
	b.sph(0.13, 0xe5483f, Vector3(0, 1.16, 0), 10, 5)
	var bm := MeshInstance3D.new()
	bm.mesh = b.build()
	bm.material_override = mat_gun
	g.add_child(bm)
	var arm := Node3D.new()
	arm.position = Vector3(0, 0.64, 0)
	arm.rotation = Vector3(0, a, 0)
	g.add_child(arm)
	var bb = MeshB.new()
	var seg := 0.42
	var n := int(round(2.0 * l / seg))
	for k in range(n):
		var px := -l + seg / 2.0 + k * seg
		bb.box(seg + 0.005, 0.22, 0.22, 0x2c313c if k % 2 else 0xf6b81c, Vector3(px, 0, 0))
		if k % 2:
			bb.cone(0.07, 0.26, 0xdfe4ea, Vector3(px, 0, 0.24), Vector3(PI / 2, 0, 0), 6)
			bb.cone(0.07, 0.26, 0xdfe4ea, Vector3(px, 0, -0.24), Vector3(-PI / 2, 0, 0), 6)
	bb.cyl(0.18, 0.32, 0x4a5160, Vector3.ZERO, Vector3.ZERO, 12)
	var am := MeshInstance3D.new()
	am.mesh = bb.build()
	am.material_override = mat_gun
	arm.add_child(am)
	return arm


func add_sign(x: float, z: float) -> void:
	var s := MeshInstance3D.new()
	s.mesh = sign_mesh
	s.material_override = mat_body
	s.position = Vector3((1.0 if x > 0.3 else -1.0) * (HALF + 0.9), 0, z + 5.5)
	lvl.add_child(s)


func clear_level() -> void:
	for c in lvl.get_children():
		lvl.remove_child(c)
		c.queue_free()


func setup_level(n: int) -> void:
	ai_lock = {"z": 1.0}
	clear_level()
	L = levels.cfg(n)
	level_n = n
	ns = 0
	ne = 0
	nu = 0
	nq = 0
	nd = 0
	sx = 0.0
	stx = 0.0
	sz = 0.0
	spd = V
	phase = "run"
	wpn = W[0]
	wpn_i = 0
	fire_acc = 0.0
	kills = 0
	end_t = 0.0
	dmg_mul = 1.0 + 0.2 * int(S["rate"])
	barrels = []
	gates = []
	obst = []
	shells = []
	flyers = []
	for it in L["list"]:
		var t: String = it["t"]
		var z: float = it["z"]
		if t == "gate":
			var sides := []
			for k in range(2):
				var pr: Array = it["p"][k]
				sides.append(make_gate_side(-2.02 if k == 0 else 2.02, z, int(pr[0]), int(pr[1]) == 1))
			var pole := Node3D.new()
			lvl.add_child(pole)
			for px in [-HALF + 0.05, 0.0, HALF - 0.05]:
				var pm := MeshInstance3D.new()
				pm.mesh = pole_mesh
				pm.material_override = mat_gun
				pm.position = Vector3(px, 0, z - 0.05)
				pole.add_child(pm)
			gates.append({"z": z, "done": false, "side": sides, "pole": pole, "pass_t": 0.0, "pick": 0})
		elif t == "barrel":
			for b in it["b"]:
				barrels.append(make_barrel(float(b["x"]), z, int(b["t"]), int(b["hp"])))
		elif t == "wire":
			make_wire(float(it["x"]), z, float(it["w"]))
			obst.append({"t": "wire", "z": z, "x": float(it["x"]), "w": float(it["w"]), "cap": int(it["cap"]), "kills": 0, "done": false})
			add_sign(float(it["x"]), z)
		elif t == "mines":
			var ms := []
			var mx := 0.0
			for q in it["ms"]:
				ms.append(make_mine(float(q[0]), float(q[1])))
				mx += float(q[0])
			obst.append({"t": "mines", "z": z, "ms": ms, "done": false})
			add_sign(mx / ms.size(), z)
		elif t == "spin":
			var arm := make_spinner(float(it["x"]), z, float(it["L"]), float(it["a"]))
			obst.append({"t": "spin", "z": z, "x": float(it["x"]), "L": float(it["L"]), "wv": float(it["wv"]), "a": float(it["a"]), "cap": int(it["cap"]), "kills": 0, "done": false, "arm": arm})
			add_sign(float(it["x"]), z)
		elif t == "enemy":
			for k in range(int(it["n"])):
				add_enemy(clampf(int(it["lane"]) * LANE * 0.6 + randf_range(-2.2, 2.2), -3.8, 3.8), z - randf_range(0, 4), float(it["hp"]), false)
	var tz: float = float(L["stop"]) - 17.0
	tank = make_tank(tz)
	tank.merge({"x": 0.0, "z": tz, "hp": float(L["boss"]), "max": float(L["boss"]), "alive": true, "fire_t": 2.5, "add_t": 4.0, "recoil": 0.0, "flash": 0.0, "shown": -1, "aim": 0.0, "dead_t": 0.0})
	(tank["lb"] as Label3D).text = str(L["boss"])
	var start_n := 6 + int(S["army"]) * 2
	for i in range(start_n):
		add_soldier(0, 0, false)
	shape_crowd()
	for i in range(ns):
		ox[i] = slot_x(i)
		oz[i] = slot_z(i)
	last_badge = -1
	ui.set_level(level_n)
	set_weapon_hud()


func set_count(target: int) -> void:
	target = clampi(target, 0, MAXS)
	if target > ns:
		while ns < target:
			if not add_soldier(slot_x(ns) + randf_range(-0.2, 0.2), slot_z(ns) + randf_range(-0.2, 0.2), true):
				break
	else:
		while ns > target:
			rem_soldier(ns - 1)


func give_weapon(w: Dictionary) -> void:
	if int(w["tier"]) < int(wpn["tier"]):
		var c := 5 + int(w["tier"]) * 4
		if mode == "play":
			S["coins"] = int(S["coins"]) + c
			save()
		banner("+" + str(c) + " altın", str(w["n"]) + " zayıf kaldı")
		snd.play("coin")
		return
	wpn = w
	wpn_i = int(w["tier"])
	set_weapon_hud()
	banner(str(w["n"]) + "!", "Yeni silah")
	snd.tune([523, 659, 784, 1046], "triangle")
	for i in range(ns):
		burst(sx + ox[i], 0.9, sz + oz[i], TIERC[w["tier"]], 1, 0.8, 0.8, 0.35)


# =====================================================================
# ---------- the squad's autopilot (menu demo and tests) ----------
func free_x(ob: Dictionary, hw: float, want: float) -> float:
	if ob["t"] != "mines":
		var r: float = (float(ob["w"]) / 2.0 + 0.3) if ob["t"] == "wire" else (float(ob["L"]) + 0.5)
		var a: float = float(ob["x"]) - r
		var b: float = float(ob["x"]) + r
		var lim := HALF - 0.35
		var best := want
		var bd := 1e9
		for pair in [[-lim, a], [b, lim]]:
			var lo: float = pair[0]
			var hi: float = pair[1]
			var l0 := lo + hw
			var h0 := hi - hw
			var ok := l0 <= h0
			var c := clampf(want, l0, h0) if ok else (lo + hi) / 2.0
			var dd := absf(c - want) + (0.0 if ok else 4.0 + l0 - h0)
			if dd < bd:
				bd = dd
				best = c
		return best
	var best := want
	var bc := 1e9
	var x := -AIMX
	while x <= AIMX + 0.01:
		var c := absf(x - want) * 0.12
		for m in ob["ms"]:
			if m["alive"]:
				var g := hw + 0.7 - absf(x - float(m["x"]))
				if g > 0.0:
					c += g
		if c < bc:
			bc = c
			best = x
		x += 0.2
	return best


func ai() -> void:
	var d := total_dps()
	var hw := blob_r * blob_ax + 0.2
	if phase == "boss":
		var tx := clampf(float(tank["x"]), -2.4, 2.4)
		for s in shells:
			if absf(float(s["tx"]) - tx) < 2.1:
				tx = float(s["tx"]) - 2.7 if float(s["tx"]) > 0.0 else float(s["tx"]) + 2.7
		stx = tx
		return
	var ob = null
	for o in obst:
		if not o["done"] and float(o["z"]) < sz + blob_d() * 2.0 + 0.6 and float(o["z"]) > sz - 10.0 and (ob == null or float(o["z"]) > float(ob["z"])):
			ob = o
	if ob != null:
		stx = free_x(ob, hw, stx)
		return
	var gz := -1e9
	var g = null
	for q in gates:
		if not q["done"] and float(q["z"]) < sz and float(q["z"]) > gz:
			gz = float(q["z"])
			g = q
	var rz := -1e9
	for b in barrels:
		if float(b["z"]) + 1.0 < sz and float(b["z"]) > rz:
			rz = float(b["z"])
	if g != null and gz > rz:
		var win := minf(maxf(0.0, sz - gz) / V, RANGE / V)
		var pick := 0
		var val := -1e9
		for k in range(2):
			var s: Dictionary = g["side"][k]
			var v: float = float(s["v"]) if s["mul"] else minf(float(s["v"]) + floor(d * win / gate_step()), float(s["v0"]) + 8.0)
			var r: float = ns * v if s["mul"] else ns + v
			if r > val:
				val = r
				pick = k
		stx = 2.02 if pick == 1 else -2.02
		return
	if rz > -1e8:
		if float(ai_lock["z"]) == rz and ai_lock.has("b") and ai_lock["b"]["alive"]:
			stx = float(ai_lock["b"]["x"])
			return
		var row := []
		for b in barrels:
			if float(b["z"]) == rz:
				row.append(b)
		var win := minf(maxf(0.0, sz - rz - 0.9) / V, RANGE / V)
		var pick = null
		for b in row:
			if b["alive"] and d * win * 0.8 >= float(b["hp"]) and int(b["w"]["tier"]) >= int(wpn["tier"]) and (pick == null or int(b["w"]["tier"]) > int(pick["w"]["tier"])):
				pick = b
		if pick == null:
			for b in row:
				if not b["alive"]:
					pick = b
					break
		if pick == null:
			pick = row[0]
			for b in row:
				if float(b["hp"]) < float(pick["hp"]):
					pick = b
		stx = float(pick["x"])
		if sz - rz < RANGE and pick["alive"]:
			ai_lock = {"z": rz, "b": pick}
		return
	stx = 0.0


# =====================================================================
# ---------- simulation ----------
func add_bullet(x: float, z: float, slope: float, dmg: float, wi: int, back: float) -> void:
	if nu >= MAXBUL:
		return
	var i := nu
	nu += 1
	ux[i] = x
	ux0[i] = x
	uz[i] = z
	uz0[i] = z
	usl[i] = slope
	ud[i] = dmg
	ul[i] = (RANGE + back) / BSPD
	uc[i] = wi


func kill_bullet(i: int) -> void:
	nu -= 1
	ux[i] = ux[nu]
	ux0[i] = ux0[nu]
	uz[i] = uz[nu]
	uz0[i] = uz0[nu]
	usl[i] = usl[nu]
	ud[i] = ud[nu]
	ul[i] = ul[nu]
	uc[i] = uc[nu]


func hit_enemy(j: int, d: float) -> void:
	eh[j] -= d
	ef[j] = 1.0


func splash(x: float, z: float, d: float) -> void:
	burst(x, 0.8, z, 0xff8a3a, 6, 2.6, 1.3, 0.4)
	for j in range(ne):
		var a := ex[j] - x
		var b := ez[j] - z
		if eh[j] > 0.0 and a * a + b * b < 2.9:
			hit_enemy(j, d * 0.6)
	snd.play("rk", 0.1)


func break_barrel(b: Dictionary, give: bool = true) -> void:
	b["alive"] = false
	(b["body"] as Node3D).visible = false
	(b["lb"] as Node3D).visible = false
	b["ring_t"] = 1.0
	if not give:
		(b["gun"] as Node3D).visible = false
	var x: float = b["x"]
	var z: float = b["z"]
	chunks(x, 0.8, z, [0xc8752e, 0x9a5424, 0xe09040, 0xd98b3c, 0x6d747e], 14, 3.4)
	burst(x, 0.9, z, 0xffc070, 8, 2.4, 1.4, 0.45)
	snd.play("brk", 0.05)
	if give:
		flyers.append({"b": b, "t": 0.0})


func hit_barrel(b: Dictionary, d: float, x: float) -> void:
	b["hp"] = float(b["hp"]) - d
	b["flash"] = 1.0
	b["shake"] = 1.0
	if randf() < 0.35:
		glow(x, randf_range(0.6, 1.2), float(b["z"]) + 0.9, 0xffe0a0, 0.7, 0.12)
	snd.play("hit", 0.06, randf_range(0.9, 1.2))
	if float(b["hp"]) <= 0.0:
		break_barrel(b)


func hit_tank(d: float, x: float) -> void:
	tank["hp"] = float(tank["hp"]) - d
	tank["flash"] = 1.0
	if randf() < 0.35:
		glow(x, randf_range(1.0, 2.4), float(tank["z"]) + 2.6, 0xffe0a0, 0.8, 0.12)
	snd.play("thit", 0.06)
	if float(tank["hp"]) <= 0.0 and tank["alive"]:
		tank["alive"] = false
		tank["dead_t"] = 0.0
		var m: StandardMaterial3D = tank["mat"]
		m.emission = Color.BLACK
		m.albedo_color = Color(0.45, 0.42, 0.42)
		shake = 1.4
		var tx: float = tank["x"]
		var tz: float = tank["z"]
		for k in range(4):
			burst(tx + randf_range(-1.5, 1.5), 1.5, tz + randf_range(-1.5, 1.5), 0xffb030 if k % 2 else 0xff5a1e, 8, 4.0, 2.6, 0.7)
		chunks(tx, 1.5, tz, [0xb8322b, 0x2a2d33, 0x4a4f58, 0xffc62e], 30, 5.0)
		snd.play("big")


func boom_at(x: float, z: float) -> void:
	burst(x, 0.4, z, 0xffa040, 12, 3.0, 1.5, 0.45)
	burst(x, 0.7, z, 0x8a8f96, 6, 1.4, 1.8, 0.8)
	chunks(x, 0.2, z, [0x5a4a3a, 0x3d4a2a, 0x6b737d], 8, 3.0)
	snd.play("mine", 0.08)
	shake = maxf(shake, 0.7)


func step(dt: float) -> void:
	time += dt
	var live := (mode == "play" or mode == "menu") and ns > 0
	shape_crowd()
	if mode == "menu" or (mode == "play" and auto):
		ai()
	if mode == "play":
		var kd := (1.0 if keys_r else 0.0) - (1.0 if keys_l else 0.0)
		if kd != 0.0:
			stx += kd * 10.0 * dt
	stx = clampf(stx, -AIMX, AIMX)
	var lim := maxf(0.0, HALF - 0.35 - blob_r * blob_ax)
	sx += clampf(clampf(stx, -lim, lim) - sx, -26.0 * dt, 26.0 * dt)
	var stop: float = L["stop"]
	if live and phase == "run":
		sz -= spd * dt
		if sz <= stop:
			sz = stop
			phase = "boss"
			banner("Tank geliyor!", "Kırmızı halkadan kaç")
			snd.play("horn")
	var kk := minf(1.0, dt * 7.0)
	for i in range(ns):
		ox[i] += (slot_x(i) - ox[i]) * kk
		oz[i] += (slot_z(i) - oz[i]) * kk
		if ss[i] < 1.0:
			ss[i] = minf(1.0, ss[i] + dt * 3.5)
		if sk[i] > 0.0:
			sk[i] = maxf(0.0, sk[i] - dt * 9.0)
	var dep := blob_d() * 2.0
	# an intact crate the crowd is not aimed at parts the crowd: soldiers at the edge step around it
	for b in barrels:
		var bx: float = b["x"]
		var bzz: float = b["z"]
		if b["alive"] and absf(sx - bx) >= CW / 2.0 and bzz < sz + dep + 1.2 and bzz > sz - 1.2:
			var lb := CW / 2.0 + 0.26
			for i in range(ns):
				if absf(sz + oz[i] - bzz) > CW / 2.0 + 0.3:
					continue
				var dx := sx + ox[i] - bx
				if absf(dx) < lb:
					var nx := bx + (-lb if dx < 0.0 else lb)
					if absf(nx) > HALF - 0.3:
						nx = bx + (lb if dx < 0.0 else -lb)
					ox[i] = nx - sx

	# firing: up to 36 gunners, each bullet carries the share of the rest.
	# every soldier fires straight ahead from where it stands; only at the tank do the shots fly to it
	if live and tank["alive"]:
		var sh := mini(ns, 36)
		var share := float(ns) / sh
		var wi := wpn_i
		var boss := phase == "boss"
		var tz := float(tank["z"]) + 2.6
		var shots := 0
		var wr: float = wpn["r"]
		var wp: int = wpn["p"]
		var wsp: float = wpn["s"]
		var dmg: float = float(wpn["d"]) * dmg_mul * share
		fire_acc = minf(fire_acc + sh * wr * dt, 40.0)
		while fire_acc >= 1.0:
			fire_acc -= 1.0
			var i := rr_i % ns
			rr_i += 1
			var x0 := SX(i) + 0.13 * crowd_s
			var z0 := sz + oz[i] - 0.5
			var dir := 0.0
			if boss:
				dir = (float(tank["x"]) + clampf(ox[i] * 0.5, -1.6, 1.6) - x0) / maxf(1.0, z0 - tz)
			for p in range(wp):
				var spread := ((p - (wp - 1) / 2.0) * wsp * 0.6) if wp > 1 else 0.0
				add_bullet(x0, z0, dir + spread, dmg, wi, oz[i])
			sk[i] = 1.0
			if randf() < 0.4:
				glow(x0, 0.74, z0 - 0.2, 0xffd27a, 1.0 if int(wpn["tier"]) > 4 else 0.7, 0.06)
			shots += 1
		if shots > 0:
			snd.play("gun_b" if int(wpn["tier"]) > 3 else "gun_s", 0.07 if wr > 6.0 else 0.13, randf_range(0.9, 1.1))

	# enemy buckets along z, so a bullet only looks at the few enemies near it
	bz0 = sz - 44.0
	bhead.fill(-1)
	for j in range(ne):
		var bi := int(floor(ez[j] - bz0))
		if bi >= 0 and bi < NB:
			bnext[j] = bhead[bi]
			bhead[bi] = j
	# targets in reach this frame
	var near_g := []
	for g in gates:
		if not g["done"] and float(g["z"]) > sz - RANGE - 4.0 and float(g["z"]) < sz + 1.0:
			near_g.append(g)
	var near_b := []
	for b in barrels:
		if b["alive"] and float(b["z"]) > sz - RANGE - 4.0 and float(b["z"]) < sz + 3.0:
			near_b.append(b)
	var tank_on: bool = phase == "boss" and tank["alive"]
	var tkx: float = tank["x"]
	var tkz: float = float(tank["z"]) + 2.6

	# bullets
	var i := nu - 1
	while i >= 0:
		var z0 := uz[i]
		var z1 := z0 - BSPD * dt
		var x := ux0[i] + usl[i] * (uz0[i] - z1)
		ux[i] = x
		uz[i] = z1
		ul[i] -= dt
		var wc := uc[i]
		var d := ud[i]
		var hz := -1e9
		var ht := 0
		var ho = null
		if absf(x) < HALF + 0.2:
			for g in near_g:
				var gzz: float = g["z"]
				if not g["done"] and gzz <= z0 and gzz >= z1 and gzz > hz:
					hz = gzz
					ht = 1
					ho = g
		for b in near_b:
			if b["alive"] and absf(x - float(b["x"])) < CW / 2.0 + 0.15:
				var fz: float = float(b["z"]) + CW / 2.0
				if fz <= z0 + 0.3 and fz >= z1 - 0.2 and fz > hz:
					hz = fz
					ht = 2
					ho = b
		if tank_on and absf(x - tkx) < 2.1:
			if tkz <= z0 + 0.3 and tkz >= z1 - 0.5 and tkz > hz:
				hz = tkz
				ht = 3
		var ej := -1
		var ejz := -1e9
		var pierce: bool = w_pierce[wc]
		var b0 := maxi(0, int(floor(z1 - 0.25 - bz0)))
		var b1 := mini(NB - 1, int(floor(z0 + 0.25 - bz0)))
		for bi in range(b0, b1 + 1):
			var j := bhead[bi]
			while j >= 0:
				if eh[j] > 0.0 and absf(ex[j] - x) < 0.5 and ez[j] <= z0 + 0.25 and ez[j] >= z1 - 0.25 and ez[j] > hz:
					if pierce:
						if randf() < 0.5:
							glow(ex[j], 0.7, ez[j], 0xffffff, 0.5, 0.08)
						hit_enemy(j, d)
					elif ez[j] > ejz:
						ejz = ez[j]
						ej = j
				j = bnext[j]
		if ej >= 0:
			hit_enemy(ej, d)
			if w_splash[wc]:
				splash(x, ez[ej], d)
			if randf() < 0.5:
				glow(x, 0.7, ez[ej], 0xffffff, 0.55, 0.08)
			kill_bullet(i)
			i -= 1
			continue
		if ht > 0:
			if ht == 1:
				var s: Dictionary = ho["side"][0 if x < 0.0 else 1]
				s["flash"] = 1.0
				if randf() < 0.3:
					glow(x, 1.5, float(ho["z"]), 0xffffff, 0.6, 0.1)
				if not s["mul"]:
					s["charge"] = float(s["charge"]) + d
					var st := gate_step()
					var ch := false
					while float(s["charge"]) >= st and int(s["v"]) < int(s["v0"]) + 8:
						s["charge"] = float(s["charge"]) - st
						s["v"] = int(s["v"]) + 1
						ch = true
					if int(s["v"]) >= int(s["v0"]) + 8:
						s["charge"] = 0.0
					if ch:
						gate_text(s)
						snd.play("gate", 0.05, 0.9 + int(s["v"]) * 0.05)
			elif ht == 2:
				hit_barrel(ho, d, x)
			else:
				hit_tank(d, x)
			if w_splash[wc]:
				splash(x, hz, d)
			kill_bullet(i)
			i -= 1
			continue
		if ul[i] <= 0.0:
			kill_bullet(i)
		i -= 1
	# enemies that took too much
	var j2 := ne - 1
	while j2 >= 0:
		if eh[j2] <= 0.0:
			rem_enemy(j2, true)
			kills += 1
		j2 -= 1

	# gates: the squad's centre picks the side
	for g in gates:
		if not g["done"] and sz <= float(g["z"]):
			g["done"] = true
			g["pass_t"] = 0.0
			var k := 0 if sx < 0.0 else 1
			var s: Dictionary = g["side"][k]
			g["pick"] = k
			var n0 := ns
			set_count(ns * int(s["v"]) if s["mul"] else ns + int(s["v"]))
			if ns >= n0:
				snd.tune([660, 880], "triangle")
			else:
				snd.play("down")
	# a crate still standing when the squad reaches it smashes, costs soldiers and gives no gun
	for b in barrels:
		if b["alive"] and not b["met"] and sz <= float(b["z"]) + CW / 2.0:
			b["met"] = true
			if ns > 0 and absf(sx - float(b["x"])) < CW / 2.0:
				var k := mini(ns, mini(3, int(ceil(float(b["hp"]) / maxf(4.0 * float(L["m"]), float(b["max"]) * 0.2)))))
				for q in range(k):
					rem_soldier(0)
				break_barrel(b, false)
				shake = maxf(shake, 0.5)
				banner("−" + str(k) + " asker", "Sandığı kıramadın")
	# obstacles: wire and the spinning beam hurt whoever touches them, a mine goes off when stepped near
	for o in obst:
		if o["t"] == "spin":
			o["a"] = float(o["a"]) + float(o["wv"]) * dt
		if o["done"]:
			continue
		var oz_: float = o["z"]
		if sz + dep < oz_ - 2.8:
			o["done"] = true
			continue
		if not live or oz_ < sz - 2.8:
			continue
		if o["t"] == "wire":
			var wx: float = o["x"]
			var hw: float = float(o["w"]) / 2.0 + 0.1
			var q := ns - 1
			while q >= 0 and int(o["kills"]) < int(o["cap"]):
				var wz := sz + oz[q]
				var qx_ := SX(q)
				if absf(wz - oz_) < 0.42 and absf(qx_ - wx) < hw:
					glow(qx_, 0.6, wz, 0xffe08a, 0.5, 0.12)
					rem_soldier(q)
					o["kills"] = int(o["kills"]) + 1
					snd.play("wire", 0.05)
				q -= 1
		elif o["t"] == "spin":
			var c := cos(float(o["a"]))
			var sn := sin(float(o["a"]))
			var ll: float = o["L"]
			var r2 := (ll + 0.6) * (ll + 0.6)
			var q := ns - 1
			while q >= 0 and int(o["kills"]) < int(o["cap"]):
				var dx := SX(q) - float(o["x"])
				var dz := sz + oz[q] - oz_
				var qq := dx * dx + dz * dz
				if qq <= r2:
					var al := dx * c - dz * sn
					var pe := dx * sn + dz * c
					if (absf(al) < ll + 0.12 and absf(pe) < 0.36) or qq < 0.3:
						glow(SX(q), 0.7, sz + oz[q], 0xfff0a0, 0.6, 0.12)
						rem_soldier(q)
						o["kills"] = int(o["kills"]) + 1
						snd.play("spin", 0.05)
				q -= 1
		else:
			for m in o["ms"]:
				var mz: float = m["z"]
				var mx: float = m["x"]
				if not m["alive"] or mz > sz + dep + 1.0 or mz < sz - 1.0:
					continue
				var hit := false
				for q in range(ns):
					var dx := SX(q) - mx
					var dz := sz + oz[q] - mz
					if dx * dx + dz * dz < 0.2:
						hit = true
						break
				if hit:
					m["alive"] = false
					(m["m"] as Node3D).visible = false
					(m["lamp"] as Node3D).visible = false
					(m["d"] as Node3D).scale = Vector3(1.7, 1.7, 1.7)
					boom_at(mx, mz)
					var k := 0
					var q := ns - 1
					while q >= 0 and k < 3:
						var dx := SX(q) - mx
						var dz := sz + oz[q] - mz
						if dx * dx + dz * dz < 0.7:
							rem_soldier(q)
							k += 1
						q -= 1
	# enemies run at the squad
	var hw_e := maxf(1.0, blob_r * blob_ax * 0.8)
	var j := ne - 1
	while j >= 0:
		if ea[j] == 0:
			if ez[j] > sz - 15.0:
				ea[j] = 1
			else:
				j -= 1
				continue
		if ef[j] > 0.0:
			ef[j] = maxf(0.0, ef[j] - dt * 6.0)
		if mode == "play" or mode == "menu":
			var tx := sx + clampf(ex[j] - sx, -hw_e, hw_e)
			ex[j] += clampf(tx - ex[j], -1.6 * dt, 1.6 * dt)
			ez[j] += 3.2 * dt
		var hit := false
		if ez[j] > sz - 0.8 and ez[j] < sz + dep + 0.8:
			for q in range(ns):
				var a := SX(q) - ex[j]
				var b := sz + oz[q] - ez[j]
				if a * a + b * b < 0.4:
					rem_soldier(q)
					rem_enemy(j, true)
					hit = true
					break
		if not hit and ez[j] > sz + 16.0:
			rem_enemy(j, false)
		j -= 1
	# the tank
	if phase == "boss" and tank["alive"] and (mode == "play" or mode == "menu"):
		tank["z"] = float(tank["z"]) + float(L["tspd"]) * dt
		var tx_: float = tank["x"]
		var tz_: float = tank["z"]
		tank["aim"] = float(tank["aim"]) + (atan2(sx - tx_, sz - tz_) - float(tank["aim"])) * minf(1.0, dt * 3.0)
		tank["fire_t"] = float(tank["fire_t"]) - dt
		if float(tank["fire_t"]) <= 0.0 and ns > 0:
			tank["fire_t"] = L["shot"]
			tank["recoil"] = 1.0
			var aim: float = tank["aim"]
			var stx_ := clampf(sx + randf_range(-0.7, 0.7), -3.6, 3.6)
			var stz := sz + blob_d() + randf_range(-0.4, 0.4)
			var m := MeshInstance3D.new()
			m.mesh = shell_mesh
			m.material_override = mat_gun
			lvl.add_child(m)
			var r := MeshInstance3D.new()
			var rq := QuadMesh.new()
			rq.size = Vector2(2.6, 2.6)
			rq.orientation = PlaneMesh.FACE_Y
			r.mesh = rq
			var rm := flat_mat(Color.WHITE, true)
			rm.albedo_texture = ring_tex(64, Color("#ff3b30"))
			r.material_override = rm
			r.position = Vector3(stx_, 0.04, stz)
			lvl.add_child(r)
			shells.append({"x0": tx_ + sin(aim) * 4.6, "z0": tz_ + cos(aim) * 4.6, "tx": stx_, "tz": stz, "t": 0.0, "dur": 1.3, "m": m, "r": r, "rm": rm})
			glow(tx_ + sin(aim) * 5.0, 2.3, tz_ + cos(aim) * 5.0, 0xffb040, 2.4, 0.15)
			burst(tx_ + sin(aim) * 5.0, 2.3, tz_ + cos(aim) * 5.0, 0x9aa3ad, 3, 0.8, 1.4, 0.6)
			snd.play("tf", 0.2)
		tank["add_t"] = float(tank["add_t"]) - dt
		if float(tank["add_t"]) <= 0.0:
			tank["add_t"] = 3.6
			for k in range(int(L["adds"])):
				add_enemy(clampf(tx_ + randf_range(-3.4, 3.4), -3.9, 3.9), tz_ + 2.6 + randf_range(0, 1.4), float(L["ahp"]), true)
		if tz_ + 2.8 >= sz - 0.3:
			var q := ns - 1
			while q >= 0:
				rem_soldier(q)
				q -= 1
			shake = 1.0
	var k2 := shells.size() - 1
	while k2 >= 0:
		var s: Dictionary = shells[k2]
		s["t"] = float(s["t"]) + dt / float(s["dur"])
		var t := minf(1.0, float(s["t"]))
		var x0: float = s["x0"]
		var z0: float = s["z0"]
		var tx: float = s["tx"]
		var tz: float = s["tz"]
		(s["m"] as Node3D).position = Vector3(x0 + (tx - x0) * t, 2.2 + (0.2 - 2.2) * t + sin(t * PI) * 4.5, z0 + (tz - z0) * t)
		var _r1: StandardMaterial3D = s["rm"]
		_r1.albedo_color.a = 0.55 + 0.45 * sin(time * 18.0)
		(s["r"] as Node3D).scale = Vector3.ONE * (1.1 - 0.25 * t)
		if float(s["t"]) >= 1.0:
			(s["m"] as Node).queue_free()
			(s["r"] as Node).queue_free()
			shells.remove_at(k2)
			shake = maxf(shake, 0.8)
			burst(tx, 0.5, tz, 0xff9a3a, 10, 3.0, 1.6, 0.45)
			burst(tx, 0.5, tz, 0x9aa3ad, 5, 1.2, 1.8, 0.7)
			snd.play("shell")
			var kk2 := 0
			var q := ns - 1
			while q >= 0 and kk2 < 6:
				var a := SX(q) - tx
				var b := sz + oz[q] - tz
				if a * a + b * b < 0.62:
					rem_soldier(q)
					kk2 += 1
				q -= 1
		k2 -= 1
	# guns fly from broken crates to the squad
	var f2 := flyers.size() - 1
	while f2 >= 0:
		var f: Dictionary = flyers[f2]
		var b: Dictionary = f["b"]
		var g: Node3D = b["gun"]
		f["t"] = float(f["t"]) + dt * 2.4
		var t := minf(1.0, float(f["t"]))
		g.position = Vector3((sx - float(b["x"])) * t, BH + 1.0 + (1.2 - BH - 1.0) * t + sin(t * PI) * 1.5, (sz + 0.5 - float(b["z"])) * t)
		g.scale = Vector3.ONE * (2.0 - 1.3 * t)
		if float(f["t"]) >= 1.0:
			g.visible = false
			flyers.remove_at(f2)
			give_weapon(b["w"])
		f2 -= 1
	# effects
	var e := nq - 1
	while e >= 0:
		ql[e] -= dt
		if ql[e] <= 0.0:
			nq -= 1
			qx[e] = qx[nq]
			qy[e] = qy[nq]
			qz[e] = qz[nq]
			qvx[e] = qvx[nq]
			qvy[e] = qvy[nq]
			qvz[e] = qvz[nq]
			ql[e] = ql[nq]
			qm[e] = qm[nq]
			qs[e] = qs[nq]
			qc[e] = qc[nq]
		else:
			qx[e] += qvx[e] * dt
			qy[e] += qvy[e] * dt
			qz[e] += qvz[e] * dt
			qvy[e] -= 2.0 * dt
			qvx[e] *= 0.96
			qvz[e] *= 0.96
		e -= 1
	e = nd - 1
	while e >= 0:
		fl[e] -= dt
		if fl[e] <= 0.0:
			nd -= 1
			fx_[e] = fx_[nd]
			fy_[e] = fy_[nd]
			fz_[e] = fz_[nd]
			fvx[e] = fvx[nd]
			fvy[e] = fvy[nd]
			fvz[e] = fvz[nd]
			fl[e] = fl[nd]
			fr[e] = fr[nd]
			fc[e] = fc[nd]
		else:
			fvy[e] -= 18.0 * dt
			fx_[e] += fvx[e] * dt
			fy_[e] += fvy[e] * dt
			fz_[e] += fvz[e] * dt
			fr[e] += dt * 9.0
			var floor_y := 0.08 if absf(fx_[e]) < HALF + 0.4 else -7.0
			if fy_[e] < floor_y:
				fy_[e] = floor_y
				fvy[e] *= -0.35
				fvx[e] *= 0.6
				fvz[e] *= 0.6
		e -= 1
	if shake > 0.0:
		shake = maxf(0.0, shake - dt * 2.5)
	# end of round
	if mode == "play":
		if not tank["alive"]:
			end_t += dt
			if end_t > 1.3:
				win()
		elif ns <= 0:
			end_t += dt
			if end_t > 0.6:
				lose()
	elif mode == "menu" and (not tank["alive"] or ns <= 0):
		end_t += dt
		if end_t > 2.0:
			setup_level(int(S["level"]))
	_hud()


# =====================================================================
# ---------- drawing ----------
func back_ease(s: float) -> float:
	var c := 1.70158
	s -= 1.0
	return 1.0 + (c + 1.0) * s * s * s + c * s * s


func draw_frame(dt: float) -> void:
	var running := phase == "run" and (mode == "play" or mode == "menu" or mode == "pause") and ns > 0
	var wi := wpn_i
	# the squad: body kits take turns, legs swing, the gun sits in the hands
	var bufs := []
	var cnt := []
	for v in mm_sb:
		bufs.append(v[1])
		cnt.append(0)
	var aL: PackedFloat32Array = mm_sl[1]
	var aR: PackedFloat32Array = mm_sr[1]
	var aG: PackedFloat32Array = mm_sg[wi][1]
	var aS: PackedFloat32Array = mm_sh[1]
	for i in range(ns):
		var s := (maxf(0.01, back_ease(ss[i])) if ss[i] < 1.0 else 1.0) * 1.3 * crowd_s
		var x := SX(i)
		var z := sz + oz[i]
		var p := time * 13.0 + sp[i]
		var sw := sin(p) * 0.75 if running else 0.0
		var bob := absf(cos(p)) * 0.07 if running else 0.0
		var k := sk[i]
		var vb := i % 3
		put(bufs[vb], cnt[vb] * 12, s, x, bob, z, 1.0, 0.0, cos(-0.08 * k), sin(-0.08 * k), 0.5)
		cnt[vb] += 1
		put(aL, i * 12, s, x, 0.0, z, 1.0, 0.0, cos(sw), sin(sw), HIP)
		put(aR, i * 12, s, x, 0.0, z, 1.0, 0.0, cos(-sw), sin(-sw), HIP)
		put(aG, i * 12, s * 0.46, x + s * 0.1, s * 0.6 + bob, z + s * (-0.34 + 0.07 * k), 1.0, 0.0, 1.0, 0.0, 0.0)
		put(aS, i * 12, s, x, 0.0, z, 1.0, 0.0, 1.0, 0.0, 0.0)
	for v in range(mm_sb.size()):
		mm_flush(mm_sb[v], cnt[v])
	mm_flush(mm_sl, ns)
	mm_flush(mm_sr, ns)
	for w in range(mm_sg.size()):
		mm_flush(mm_sg[w], ns if w == wi else 0)
	# the red enemies face the squad
	var ebufs := []
	var ecnt := []
	for v in mm_eb:
		ebufs.append(v[1])
		ecnt.append(0)
	var eL: PackedFloat32Array = mm_el[1]
	var eR: PackedFloat32Array = mm_er[1]
	var eG: PackedFloat32Array = mm_eg[1]
	for j in range(ne):
		var s := 1.3 * (1.0 + ef[j] * 0.12)
		var x := ex[j]
		var z := ez[j]
		var r := ea[j] == 1
		var p := time * 13.0 + ep[j]
		var sw := sin(p) * 0.75 if r else 0.0
		var bob := absf(cos(p)) * 0.07 if r else 0.0
		var vb := j % 2
		put(ebufs[vb], ecnt[vb] * 12, s, x, bob, z, -1.0, 0.0, 1.0, 0.0, 0.5)
		ecnt[vb] += 1
		put(eL, j * 12, s, x, 0.0, z, -1.0, 0.0, cos(sw), sin(sw), HIP)
		put(eR, j * 12, s, x, 0.0, z, -1.0, 0.0, cos(-sw), sin(-sw), HIP)
		put(eG, j * 12, s * 0.46, x - s * 0.1, s * 0.6 + bob, z - s * -0.34, -1.0, 0.0, 1.0, 0.0, 0.0)
		put(aS, (ns + j) * 12, s, x, 0.0, z, 1.0, 0.0, 1.0, 0.0, 0.0)
	for v in range(mm_eb.size()):
		mm_flush(mm_eb[v], ecnt[v])
	mm_flush(mm_el, ne)
	mm_flush(mm_er, ne)
	mm_flush(mm_eg, ne)
	mm_flush(mm_sh, ns + ne)
	# bullets: real rounds, nose first, a little bigger for the heavy guns
	var aB: PackedFloat32Array = mm_bul[1]
	for i in range(nu):
		var ry := -atan(usl[i])
		put(aB, i * 16, w_bs[uc[i]], ux[i], 0.72, uz[i], cos(ry), sin(ry), 1.0, 0.0, 0.0)
		put_col(aB, i * 16, w_col[uc[i]])
	mm_flush(mm_bul, nu)
	# sparks face the camera
	var cb := cam.global_transform.basis
	var aF: PackedFloat32Array = mm_fx[1]
	for i in range(nq):
		var f := ql[i] / qm[i]
		var s := qs[i] * (0.55 + 0.45 * f) * ((1.6 - f * 0.6) if qm[i] > 0.3 else 1.0)
		var o := i * 16
		aF[o] = cb.x.x * s
		aF[o + 1] = cb.y.x * s
		aF[o + 2] = cb.z.x * s
		aF[o + 3] = qx[i]
		aF[o + 4] = cb.x.y * s
		aF[o + 5] = cb.y.y * s
		aF[o + 6] = cb.z.y * s
		aF[o + 7] = qy[i]
		aF[o + 8] = cb.x.z * s
		aF[o + 9] = cb.y.z * s
		aF[o + 10] = cb.z.z * s
		aF[o + 11] = qz[i]
		var c := qc[i]
		put_col(aF, o, Color(c.r, c.g, c.b, minf(1.0, f * 1.6)))
	mm_flush(mm_fx, nq)
	var aD: PackedFloat32Array = mm_deb[1]
	for i in range(nd):
		put(aD, i * 16, minf(1.0, fl[i] * 2.0), fx_[i], fy_[i], fz_[i], cos(fr[i]), sin(fr[i]), cos(fr[i] * 0.7), sin(fr[i] * 0.7), 0.0)
		put_col(aD, i * 16, fc[i])
	mm_flush(mm_deb, nd)
	# crates
	for b in barrels:
		if b["alive"]:
			if float(b["flash"]) > 0.0:
				b["flash"] = maxf(0.0, float(b["flash"]) - dt * 7.0)
			if float(b["shake"]) > 0.0:
				b["shake"] = maxf(0.0, float(b["shake"]) - dt * 6.0)
			var fl_: float = b["flash"]
			(b["mat"] as StandardMaterial3D).emission = Color(fl_ * 0.55, fl_ * 0.4, fl_ * 0.3)
			var body: Node3D = b["body"]
			body.position.x = sin(time * 70.0) * 0.05 * float(b["shake"])
			body.scale = Vector3(1.0 + 0.04 * fl_, 1.0 - 0.03 * fl_, 1.0 + 0.04 * fl_)
			var v := maxi(0, int(ceil(float(b["hp"]))))
			if v != int(b["shown"]):
				b["shown"] = v
				(b["lb"] as Label3D).text = str(v)
			var gun: Node3D = b["gun"]
			gun.position = Vector3(0, BH + 1.0 + sin(time * 2.4 + float(b["spin"])) * 0.1, 0)
			gun.rotation = Vector3(0.18, time * 1.3 + float(b["spin"]), 0.12)
			var _r2: StandardMaterial3D = b["rmat"]
			_r2.albedo_color.a = 0.42 + 0.14 * sin(time * 4.0 + float(b["spin"]))
		elif float(b["ring_t"]) > 0.0:
			b["ring_t"] = maxf(0.0, float(b["ring_t"]) - dt * 2.0)
			var _r3: StandardMaterial3D = b["rmat"]
			_r3.albedo_color.a = 0.5 * float(b["ring_t"])
	# gates
	for g in gates:
		for s in g["side"]:
			if float(s["flash"]) > 0.0:
				s["flash"] = maxf(0.0, float(s["flash"]) - dt * 6.0)
				(s["f"] as Node3D).scale = Vector3.ONE * (1.0 + float(s["flash"]) * 0.06)
		if g["done"] and float(g["pass_t"]) < 1.0:
			g["pass_t"] = minf(1.0, float(g["pass_t"]) + dt * 2.5)
			var f := 1.0 - float(g["pass_t"])
			for k in range(2):
				var s: Dictionary = g["side"][k]
				var _r4: StandardMaterial3D = s["pmat"]
				_r4.albedo_color.a = 0.8 * f
				var _r5: StandardMaterial3D = s["gmat"]
				_r5.albedo_color.a = 0.3 * f
				var _r6: Label3D = s["lab"]
				_r6.modulate.a = f
				if k == int(g["pick"]):
					(s["f"] as Node3D).scale = Vector3.ONE * (1.0 + float(g["pass_t"]) * 0.5)
				if f <= 0.0:
					(s["g"] as Node3D).visible = false
			(g["pole"] as Node3D).visible = float(g["pass_t"]) < 0.5
	for o in obst:
		if o["t"] == "spin":
			var _r7: Node3D = o["arm"]
			_r7.rotation.y = float(o["a"])
		elif o["t"] == "mines":
			for m in o["ms"]:
				if m["alive"]:
					(m["lamp"] as Node3D).visible = sin(time * 9.0 + float(m["ph"])) > -0.2
	# the tank
	if not tank.is_empty():
		var g: Node3D = tank["g"]
		g.position = Vector3(float(tank["x"]), 0, float(tank["z"]))
		var tur: Node3D = tank["tur"]
		var lb: Label3D = tank["lb"]
		if tank["alive"]:
			if float(tank["flash"]) > 0.0:
				tank["flash"] = maxf(0.0, float(tank["flash"]) - dt * 8.0)
			var tf: float = tank["flash"]
			(tank["mat"] as StandardMaterial3D).emission = Color(tf * 0.3, tf * 0.2, tf * 0.15)
			if float(tank["recoil"]) > 0.0:
				tank["recoil"] = maxf(0.0, float(tank["recoil"]) - dt * 3.0)
			tur.rotation.y = float(tank["aim"]) + PI
			tur.position.z = -0.25 + float(tank["recoil"]) * 0.3 * cos(float(tank["aim"]))
			var _r8: Node3D = tank["hull"]
			_r8.position.y = absf(sin(time * 9.0)) * 0.03 if phase == "boss" else 0.0
			var v := maxi(0, int(ceil(float(tank["hp"]))))
			if v != int(tank["shown"]):
				tank["shown"] = v
				lb.text = str(v)
			lb.visible = float(tank["z"]) > sz - 34.0
		else:
			tank["dead_t"] = float(tank["dead_t"]) + dt
			var dtt: float = tank["dead_t"]
			lb.visible = false
			tur.position.y = 1.5 + dtt * 7.0 - dtt * dtt * 9.0
			tur.rotation.x = dtt * 4.0
			if tur.position.y < 0.0:
				tur.visible = false
			if randf() < dt * 14.0:
				glow(float(tank["x"]) + randf_range(-1.2, 1.2), 1.5 + randf(), float(tank["z"]) + randf_range(-1.5, 1.5), 0xff7a2a if randf() < 0.5 else 0x6b6f75, 1.8, 0.7, 0, 1.6, 0)
	if ns != last_badge:
		last_badge = ns
		badge.text = str(ns)
	badge.visible = ns > 0
	badge.position = Vector3(sx, 2.35 + 0.5 * cam_k, sz + blob_d() * 0.5)
	cam_b += ((1.0 if phase == "boss" else 0.0) - cam_b) * minf(1.0, dt * 2.0)
	cam_k += (clampf((blob_d() - 1.1) / 1.9, 0.0, 1.0) - cam_k) * minf(1.0, dt * 1.5)
	cam_m += ((1.0 if mode == "menu" else 0.0) - cam_m) * minf(1.0, dt * 2.5)
	cam_x += (sx - cam_x) * minf(1.0, dt * 5.0)
	cam_z += (sz + blob_d() * 0.55 + 3.4 * cam_m - cam_z) * minf(1.0, dt * 8.0)
	place_cam(cam_x, cam_z, cam_b, cam_k)


# =====================================================================
# ---------- HUD, modes, menu ----------
func _hud() -> void:
	if int(S["coins"]) != hud_coins:
		hud_coins = int(S["coins"])
		ui.set_coins(hud_coins)
	ui.set_progress(clampf(sz / float(L["stop"]), 0.0, 1.0))
	var boss := phase == "boss" and mode == "play"
	ui.set_boss(boss, maxi(0, int(ceil(float(tank["hp"])))), maxf(0.0, float(tank["hp"])) / float(tank["max"]))


func set_weapon_hud() -> void:
	var v := snappedf(dps(wpn) * dmg_mul, 0.1)
	var t := str(v).replace(".", ",")
	if t.ends_with(",0"):
		t = t.substr(0, t.length() - 2)
	ui.set_weapon(wpn["id"], wpn["n"], "Asker başı " + t + " hasar/sn", hexc(TIERC[wpn["tier"]]))


func banner(t: String, sub: String = "") -> void:
	if mode != "play":
		return
	ui.show_banner(t, sub)


func price(lv: int) -> int:
	return 25 + 25 * lv


func render_menu() -> void:
	ui.set_level(int(S["level"]))
	var inc := str(snappedf(inc_mul(), 0.01)).replace(".", ",")
	var vals := {"army": str(6 + 2 * int(S["army"])), "rate": "%" + str(100 + 20 * int(S["rate"])), "inc": "×" + inc}
	for k in ["army", "rate", "inc"]:
		var p := price(int(S[k]))
		ui.set_upgrade(k, vals[k], p, int(S["coins"]) >= p)
	hud_coins = -1
	ui.set_coins(int(S["coins"]))


func _buy(k: String) -> void:
	var p := price(int(S[k]))
	if int(S["coins"]) < p:
		return
	S["coins"] = int(S["coins"]) - p
	S[k] = int(S[k]) + 1
	save()
	snd.play("ui", 0.0, 1.0 + 0.08 * int(S[k]))
	render_menu()
	ui.pop_upgrade(k)


func set_mode(m: String) -> void:
	mode = m
	ui.set_mode(m)


func to_menu() -> void:
	set_mode("menu")
	setup_level(int(S["level"]))
	for i in range(40):
		step(1.0 / 30.0)
	render_menu()
	ui.show_panel("menu")


func start() -> void:
	set_mode("play")
	setup_level(int(S["level"]))
	ui.show_panel("")
	ui.show_weapon(true)
	ui.show_hint(true)
	ui.fade_hint(4.0)


func win() -> void:
	reward = int(round((25 + 10 * level_n + ns) * inc_mul()))
	S["coins"] = int(S["coins"]) + reward
	S["level"] = level_n + 1
	save()
	set_mode("win")
	ui.set_rewards(reward, 0)
	for k in range(5):
		burst(sx + randf_range(-2, 2), 3.0, sz - 3.0 + randf_range(-2, 2), [0xffc62e, 0x2f7df6, 0xffffff, 0x7ee07a][k % 4], 10, 4.0, 0.7, 1.2)
	snd.tune([523, 659, 784, 1046], "triangle")
	get_tree().create_timer(0.5).timeout.connect(func():
		if mode == "win":
			ui.show_panel("win"))


func lose() -> void:
	reward = int(round((8 + 2 * level_n) * inc_mul()))
	S["coins"] = int(S["coins"]) + reward
	save()
	set_mode("lose")
	ui.set_rewards(0, reward)
	snd.tune([392, 330, 262], "saw")
	get_tree().create_timer(0.4).timeout.connect(func():
		if mode == "lose":
			ui.show_panel("lose"))


func pause() -> void:
	if mode != "play":
		return
	set_mode("pause")
	keys_l = false
	keys_r = false
	drag_on = false
	ui.show_panel("pause")


func resume() -> void:
	if mode != "pause":
		return
	set_mode("play")
	ui.show_panel("")
	ui.show_weapon(true)


func _toggle_mute() -> void:
	S["muted"] = not bool(S["muted"])
	snd.muted = S["muted"]
	save()
	ui.set_muted(S["muted"])


func _upd_view() -> void:
	var v: Array = upd.view()
	ui.set_update(v[0], v[1], v[2], v[3])


# ---------- input: drag anywhere or hold the arrow keys to slide left and right ----------
func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			drag_on = true
			drag_x = ev.position.x
			drag_t = stx
		else:
			drag_on = false
	elif ev is InputEventMouseMotion and drag_on and mode == "play":
		var v: float = drag_t + (ev.position.x - drag_x) * px_w * 1.25
		stx = clampf(v, -AIMX, AIMX)
		if v != stx:
			drag_t = stx
			drag_x = ev.position.x
		ui.fade_hint(1.2)
	elif ev is InputEventKey:
		var k: int = ev.keycode
		if ev.pressed and not ev.echo and (k == KEY_ESCAPE or k == KEY_P):
			if mode == "pause":
				resume()
			else:
				pause()
		if k == KEY_LEFT or k == KEY_A:
			keys_l = ev.pressed
		if k == KEY_RIGHT or k == KEY_D:
			keys_r = ev.pressed


# ---------- phone hooks: back button and leaving the app ----------
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if mode == "play":
			pause()
		elif mode == "pause":
			resume()
		elif mode == "win" or mode == "lose":
			to_menu()
		else:
			get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if mode == "play" and not auto:
			pause()


# ---------- frame rate guard: lower the 3D resolution, then smoothing, if a phone keeps dropping frames ----------
func _tune_quality(raw: float) -> void:
	if mode != "play":
		q_t = 0.0
		q_n = 0
		q_warm = 0.0
		return
	q_warm += raw
	if q_warm < 2.0:
		return
	q_t += raw
	q_n += 1
	if q_t < 3.0:
		return
	var fps := q_n / q_t
	q_t = 0.0
	q_n = 0
	if fps >= 45.0:
		return
	var vp := get_viewport()
	if q_step == 0:
		vp.scaling_3d_scale = 0.8
	elif q_step == 1:
		vp.msaa_3d = Viewport.MSAA_DISABLED
	elif q_step == 2:
		vp.scaling_3d_scale = 0.65
	q_step += 1


func _process(delta: float) -> void:
	var dt := minf(0.05, delta)
	_tune_quality(minf(0.25, delta))
	if mode != "pause":
		var t0 := Time.get_ticks_usec()
		step(dt)
		step_us += Time.get_ticks_usec() - t0
		step_n += 1
		draw_frame(dt)
	else:
		draw_frame(0.0)
