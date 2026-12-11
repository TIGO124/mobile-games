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
func play_level(n: int, max_s: float, look: bool) -> String:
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
	while t < max_s:
		steps(3, not look)
		if look:
			game.draw_frame(0.1)
		t += 0.1
		fired = maxi(fired, game.nu)
		# every bullet flies straight ahead until the tank fight; then the shots go at the tank
		var shotgun: bool = int(game.wpn["p"]) > 1
		for i in range(game.nu):
			if game.phase == "run" and not shotgun and absf(game.usl[i]) > 0.0001:
				straight_ok = false
			if game.phase == "boss" and absf(game.usl[i]) > 0.001:
				aimed = true
		if look and not shot_run and game.sz < -48.0:
			shot_run = true
			await shot("2_kosu_l%d" % n)
		if look and not shot_boss and game.phase == "boss" and game.nu > 20:
			shot_boss = true
			await shot("3_tank_l%d" % n)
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
	print("level %d: %s after %.1fs, soldiers %d, kills %d, weapon %s, gates %d, crates broken %d, most bullets %d, aimed at tank %s" % [n, res, t, game.ns, game.kills, game.wpn["n"], gates_seen, crates_broken, fired, aimed])
	check(straight_ok, "level %d: a bullet left the straight line before the tank fight" % n)
	check(fired > 0, "level %d: no bullets were fired" % n)
	check(res != "timeout", "level %d: did not end in %ds" % [n, int(max_s)])
	if game.phase == "boss" and game.tank["alive"] == false:
		check(aimed, "level %d: shots never went at the tank" % n)
	return res


func _run() -> void:
	print("TEST start, Godot ", Engine.get_version_info()["string"], ", renderer ", RenderingServer.get_current_rendering_method())
	if shots_dir != "":
		get_viewport().size = Vector2i(450, 800)
		for i in range(10):
			game.draw_frame(0.1)
			await get_tree().process_frame
		await shot("1_menu")
	# level 1 must be winnable by the autopilot
	var r := await play_level(1, 150.0, shots_dir != "")
	check(r == "win", "level 1: autopilot did not win (" + r + ")")
	if shots_dir != "":
		await get_tree().create_timer(0.8).timeout
		await shot("4_kazandi")
	for n in [2, 3, 5, 8]:
		await play_level(n, 170.0, false)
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
	game.to_menu()
	if fails.is_empty():
		print("TEST PASS")
		get_tree().quit(0)
	else:
		print("TEST FAIL count ", fails.size())
		get_tree().quit(1)
