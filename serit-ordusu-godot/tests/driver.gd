extends Node
## Test driver, started with: godot --path . -- --test   (add --shots=DIR to save pictures)
## It drives the game step by step at a fixed 30 steps a second, plays levels on autopilot,
## checks the rules that matter, measures the cost of one step and prints TEST PASS or TEST FAIL.

var game
var fails := []
var shots_dir := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
	game.set_process(false)
	call_deferred("_run")


func check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)
		print("TEST FAIL: ", what)


func steps(n: int, draw: bool = true) -> void:
	for i in range(n):
		game.step(1.0 / 30.0)
		if draw:
			game.draw_frame(1.0 / 30.0)


func shot(name: String) -> void:
	if shots_dir == "":
		return
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shots_dir)
	img.save_png(shots_dir.path_join(name + ".png"))
	print("shot ", name, " ", img.get_size())


## play one level on autopilot; returns "win", "lose" or "timeout"
func play_level(n: int, max_s: float, look: bool, run_shot: bool = true) -> String:
	game.S["level"] = n
	game.start()
	game.auto = true
	var straight_ok := true
	var aimed := false
	var fired := 0
	var gates_seen := 0
	var crates_broken := 0
	var t := 0.0
	var shot_run := false
	var shot_boss := false
	var kind: String = game.tank["kind"]
	check(kind == game.BOSS_KINDS[(n - 1) % 4], "level %d: wrong boss %s" % [n, kind])
	while t < max_s:
		steps(3, not look)
		if look:
			game.draw_frame(0.1)
		t += 0.1
		fired = maxi(fired, game.nu)
		# every bullet flies straight ahead until the tank fight; then the shots go at the tank
		for i in range(game.nu):
			var spread_gun: bool = game.uc[i] < game.W.size() and int(game.W[game.uc[i]]["p"]) > 1
			if game.phase == "run" and not spread_gun and absf(game.usl[i]) > 0.0001:
				straight_ok = false
			if game.phase == "boss" and absf(game.usl[i]) > 0.001:
				aimed = true
		# a passed gate stays on screen until the camera is past it
		for g in game.gates:
			if g["done"] and float(g["z"]) > game.sz + 0.5 and float(g["z"]) < game.sz + 6.0:
				check((g["side"][0]["g"] as Node3D).visible and (g["pole"] as Node3D).visible, "level %d: a gate vanished right after it was passed" % n)
		if look and run_shot and not shot_run and game.sz < -48.0:
			shot_run = true
			await shot("2_kosu_l%d" % n)
		if look and not shot_boss and game.phase == "boss" and game.nu > 20:
			shot_boss = true
			await shot("3_boss_%d_%s" % [n, kind])
		elif look:
			await get_tree().process_frame
		if game.mode == "win" or game.mode == "lose":
			break
	for g in game.gates:
		if g["done"]:
			gates_seen += 1
	for b in game.barrels:
		if not b["alive"]:
			crates_broken += 1
	var res: String = game.mode if (game.mode == "win" or game.mode == "lose") else "timeout"
	print("level %d (%s): %s after %.1fs, soldiers %d, kills %d, weapon %s, gates %d, crates broken %d, most bullets %d, aimed at tank %s" % [n, kind, res, t, game.ns, game.kills, game.wpn["n"], gates_seen, crates_broken, fired, aimed])
	check(straight_ok, "level %d: a bullet left the straight line before the tank fight" % n)
	check(fired > 0, "level %d: no bullets were fired" % n)
	check(res != "timeout", "level %d: did not end in %ds" % [n, int(max_s)])
	if game.phase == "boss" and game.tank["alive"] == false:
		check(aimed, "level %d: shots never went at the tank" % n)
	return res


func _run() -> void:
	print("TEST start, Godot ", Engine.get_version_info()["string"], ", renderer ", RenderingServer.get_current_rendering_method())
	# start from a clean save: no units, no upgrades
	game.S = {"level": 1, "coins": 0, "rate": 0, "army": 0, "inc": 0, "muted": false, "units": [], "unit": "", "quality": "auto", "noads": false}
	game.save()
	game.to_menu()
	# the baked Quaternius models and the game icons are in the build
	for nm in ["character_soldier_a", "character_soldier_b", "character_soldier_c", "character_soldier_gold", "character_enemy_a", "character_enemy_b", "character_enemy_boss"]:
		check(game.som(nm).size() == 3, "model %s did not load" % nm)
	check(game.som("guns").size() == 7, "guns did not load")
	check(game.som("tank_red").size() == 2 and game.som("tank_blue").size() == 2, "tank did not load")
	check(game.som("ship").size() == 1, "ship did not load")
	for ic in ["coin", "gear", "shop", "army", "power", "income", "noads", "unit_super", "unit_tank", "unit_heli", "pistol", "smg", "shotgun", "rifle", "sniper", "minigun", "rocket", "plasma"]:
		check(game.ui.ico(ic) != null, "icon %s missing" % ic)
	if shots_dir != "":
		get_viewport().size = Vector2i(450, 800)
		for i in range(10):
			game.draw_frame(0.1)
			await get_tree().process_frame
		await shot("1_menu")
		game.ui.open_side("settings")
		await shot("1b_ayarlar")
		game.ui.open_side("shop")
		await get_tree().create_timer(0.4).timeout
		await shot("1c_magaza")
		game.ui.open_side("menu")
	# level 1 must be winnable by the autopilot
	var r := await play_level(1, 150.0, shots_dir != "")
	check(r == "win", "level 1: autopilot did not win (" + r + ")")
	if shots_dir != "":
		await get_tree().create_timer(0.8).timeout
		await shot("4_kazandi")
	for n in [2, 3, 4]:
		await play_level(n, 170.0, shots_dir != "", false)
	for n in [5, 6, 7, 8]:
		await play_level(n, 170.0, false)
	# the shop: units are not sold for coins; a Google Play purchase gives one, and the picked one joins the next round
	game.to_menu()
	game.S["coins"] = 5000
	for u in ["super", "tank", "heli"]:
		game.to_menu()
		var c0: int = game.S["coins"]
		game._shop(u)
		check(not (u in game.S["units"]) and int(game.S["coins"]) == c0, "shop: " + u + " was sold for coins")
		game._paid(u)
		check(u in game.S["units"] and game.S["unit"] == u and int(game.S["coins"]) == c0, "shop: Google Play purchase of " + u + " did not work")
		game.S["level"] = 5
		game.start()
		game.auto = true
		check(not game.ally.is_empty() and game.ally["kind"] == u, "shop: " + u + " did not join the round")
		var mine := 0
		for k in range(150):
			steps(3, shots_dir == "")
			if shots_dir != "":
				game.draw_frame(0.1)
				await get_tree().process_frame
			for i in range(game.nu):
				if game.uc[i] >= game.W.size():
					mine += 1
			if k == 70:
				await shot("6_birim_" + u)
			if game.mode != "play":
				break
		print("unit %s: %d of its rounds seen" % [u, mine])
		check(mine > 0, "shop: " + u + " never fired")
	game._shop("heli")
	check(game.S["unit"] == "", "shop: tapping the picked unit should put it away")
	var c1: int = game.S["coins"]
	game._shop("tank")
	check(game.S["unit"] == "tank" and int(game.S["coins"]) == c1, "shop: picking an owned unit cost coins")
	# the upgrade buttons spend coins and save
	game.to_menu()
	game.S["coins"] = 500
	var army0: int = game.S["army"]
	game._buy("army")
	check(int(game.S["army"]) == army0 + 1 and int(game.S["coins"]) == 500 - game.price(army0), "upgrade did not work")
	# the cost of one step with the biggest crowd and many enemies and bullets
	game.S["level"] = 3
	game.start()
	game.auto = true
	game.set_count(140)
	for k in range(150):
		game.add_enemy(randf_range(-3.8, 3.8), game.sz - 22.0 - k * 0.1, 1000000.0, true)
	game.wpn = game.W[5]
	game.wpn_i = 5
	var t0 := Time.get_ticks_usec()
	var n := 0
	var most_b := 0
	for i in range(90):
		game.step(1.0 / 30.0)
		n += 1
		most_b = maxi(most_b, game.nu)
	var us := (Time.get_ticks_usec() - t0) / float(n)
	t0 = Time.get_ticks_usec()
	for i in range(90):
		game.draw_frame(1.0 / 30.0)
	var dus := (Time.get_ticks_usec() - t0) / 90.0
	print("PERF step %.2f ms, draw %.2f ms with %d soldiers, %d enemies, %d bullets" % [us / 1000.0, dus / 1000.0, game.ns, game.ne, most_b])
	if shots_dir != "":
		await shot("5_kalabalik")
	# the shop: order, real-money buttons, and what a Google Play purchase grants
	game.to_menu()
	var order := []
	for it in game.ui.SHOP:
		order.append(it["id"])
	check(order == ["noads", "super", "heli", "tank"], "shop order is " + str(order))
	check(game.ui.SHOP[3]["tl"] == "399,49 TL" and game.ui.SHOP[2]["tl"] == "249,99 TL", "shop: wrong TL price")
	game.S["units"] = []
	game.S["unit"] = ""
	game.S["noads"] = false
	game._shop_pay("tank")
	check(not ("tank" in game.S["units"]), "shop: a real-money button gave the unit without Google Play")
	check(game.ui.l_shop_note.text.contains("Google Play"), "shop: no note when Google Play is missing")
	game._paid("tank")
	check("tank" in game.S["units"] and game.S["unit"] == "tank", "shop: a Google Play purchase did not give the tank")
	game._paid("noads")
	check(bool(game.S["noads"]), "shop: no-ads purchase not kept")
	game._shop_view()
	check((game.ui.shop_rows["noads"]["pay"] as Button).disabled, "shop: no-ads still for sale after buying")
	if shots_dir != "":
		get_viewport().size = Vector2i(450, 800)
		game.ui.open_side("shop")
		await get_tree().create_timer(0.4).timeout
		await shot("1d_magaza_alindi")
		game.ui.open_side("menu")
		await gallery()
	game.to_menu()
	if fails.is_empty():
		print("TEST PASS")
		get_tree().quit(0)
	else:
		print("TEST FAIL count ", fails.size())
		get_tree().quit(1)


## close-up pictures of the baked models at phone resolution, to catch broken meshes
func gallery() -> void:
	get_viewport().size = Vector2i(1080, 1920)
	game.ui.root.visible = false
	var g := Node3D.new()
	g.position = Vector3(0, -300, 0)
	game.add_child(g)
	var cam := Camera3D.new()
	cam.fov = 40.0
	g.add_child(cam)
	cam.current = true
	var mat = game.vmat(0.8)
	var row := []
	for nm in ["character_soldier_a", "character_soldier_b", "character_soldier_c", "character_enemy_a", "character_enemy_b"]:
		var q: Dictionary = game.som(nm)
		var n := Node3D.new()
		for pn in q:
			var mi := MeshInstance3D.new()
			mi.mesh = q[pn]
			mi.material_override = mat
			if pn.begins_with("leg"):
				mi.position = Vector3(0, game.HIP, 0)
			n.add_child(mi)
		if not nm.contains("enemy"):
			var gm := MeshInstance3D.new()
			gm.mesh = game.w_mesh[3]
			gm.material_override = mat
			gm.scale = Vector3.ONE * game.GUN_S
			gm.position = game.GUN_O
			n.add_child(gm)
		row.append(n)
	for i in range(row.size()):
		var n: Node3D = row[i]
		n.position = Vector3((i % 3 - 1) * 0.95, 0, -(i / 3) * 1.6)
		n.rotation.y += PI
		g.add_child(n)
	cam.look_at_from_position(g.global_position + Vector3(0, 1.4, 4.6), g.global_position + Vector3(0, 0.55, -0.6), Vector3.UP)
	await shot("7_modeller_askerler")
	for n in row:
		n.queue_free()
	# the bosses
	var gold := Node3D.new()
	g.add_child(gold)
	game._giant_model(gold, mat, true)
	gold.position = Vector3(-2.2, 0, 0)
	gold.scale = Vector3.ONE * 2.0
	var red := Node3D.new()
	g.add_child(red)
	game._giant_model(red, mat, false)
	red.position = Vector3(2.2, 0, 0)
	red.scale = Vector3.ONE * 2.0
	cam.look_at_from_position(g.global_position + Vector3(0, 2.6, 7.5), g.global_position + Vector3(0, 1.2, 0), Vector3.UP)
	await shot("7b_modeller_devler")
	gold.queue_free()
	red.queue_free()
	var tk := Node3D.new()
	g.add_child(tk)
	game._tank_model(tk, mat, false)
	tk.rotation.y = PI * 0.8
	cam.look_at_from_position(g.global_position + Vector3(0, 3.5, 7.0), g.global_position + Vector3(0, 0.8, 0), Vector3.UP)
	await shot("7c_modeller_tank")
	tk.queue_free()
	var sp := Node3D.new()
	g.add_child(sp)
	game._ship_model(sp, mat)
	sp.rotation.y = PI * 0.65
	cam.look_at_from_position(g.global_position + Vector3(0, 7.0, 16.0), g.global_position + Vector3(0, 2.5, 0), Vector3.UP)
	await shot("7d_modeller_gemi")
	g.queue_free()
	game.cam.current = true
	game.ui.root.visible = true
	get_viewport().size = Vector2i(450, 800)
