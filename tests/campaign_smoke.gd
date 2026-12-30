extends SceneTree
var failed := false
var gd: Node
var game: Node
var report: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if not value:
		push_error("FAIL: " + message)
		failed = true
	else:
		report.append("OK: " + message)
		print(report[-1])

func wait_frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame

func buttons(node: Node) -> Array[Button]:
	var result: Array[Button] = []
	for child in node.get_children():
		if child is Button: result.append(child)
		result.append_array(buttons(child))
	return result

func press_text(node: Node, words: String) -> bool:
	for b in buttons(node):
		if b.text == words and not b.disabled and b.is_visible_in_tree():
			b.pressed.emit()
			await process_frame
			return true
	return false

func _run() -> void:
	gd = root.get_node("GameData")
	# This smoke is run with separate XDG_DATA_HOME. It deliberately verifies persistence.
	gd.unlocked = 0
	gd.records = [0,0,0,0,0,0,0,0,0,0] as Array[int]
	gd.medals = [0,0,0,0,0,0,0,0,0,0] as Array[int]
	gd.quest_medals = [false,false,false,false,false,false,false,false,false,false] as Array[bool]
	gd.difficulty = 1
	gd.route_difficulty = 1
	gd.xp = 0
	gd.total_deliveries = 0
	gd.total_stamps = 0
	gd.route_checkpoint.clear()
	gd.endless_best = 0
	gd.reduced_motion = false
	gd.voice_volume = 1.0
	gd.save_progress()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await wait_frames(5)
	var menu := current_scene
	check(menu.current_screen == "home", "real menu entered")
	check(await press_text(menu, "Настройки"), "settings reachable")
	check(menu.current_screen == "settings", "settings Russian page")
	check(await press_text(menu,"Озвучка"),"voice notices reachable")
	check(menu.current_screen=="licenses","license view")
	check(await press_text(menu,"Назад"),"license back")
	check(await press_text(menu, "Меньше движения: нет"), "reduced motion toggle")
	check(gd.reduced_motion, "reduced motion enabled")
	check(await press_text(menu, "Меньше движения: да"), "reduced motion toggled off")
	check(await press_text(menu, "Обновить игру"), "update entry reachable")
	check(menu.current_screen == "update", "update section")
	check(await press_text(menu, "Назад"), "update back")
	check(await press_text(menu, "Назад"), "settings back")
	check(await press_text(menu, "Карта города  ·  0 / 10"), "campaign chapter chooser")
	check(await press_text(menu,"Схема"),"city overview accessible")
	check(menu.current_screen=="city" and menu.find_child("CityNode10",true,false)!=null,"connected city has 10 routes")
	check(await press_text(menu,"Назад"),"city overview back")
	check(await press_text(menu,"Новые районы · 5–8"),"new districts page")
	check(menu.find_child("Route5",true,false)!=null,"new route cards available")
	check(await press_text(menu,"Старый город · 1–4"),"first map page restored")
	var route1: Button = menu.find_child("Route1", true, false)
	var route2: Button = menu.find_child("Route2", true, false)
	check(route1 != null and not route1.disabled and route2 != null and route2.disabled, "initial route unlocked only")
	route1.pressed.emit()
	await wait_frames(5)
	game = current_scene
	check(game.status == "dialogue" and paused, "intro pauses gameplay")
	check(game.voice.stream != null and game.voice.playing and game.voice.stream.get_length() > 1.0, "real imported dialogue stream playing while game paused")
	check(await press_text(game, "Далее"), "voiced dialogue advance")
	check(await press_text(game, "Пропустить"), "dialogue skip")
	check(game.status == "running" and not paused, "intro resumes actual physics")

	# Real game collisions/physics on first route; intentionally hit a hazard,
	# then checkpoint/fail recovery, then complete every route via actual jumping.
	await wait_frames(25)
	game.player.request_jump()
	await wait_frames(4)
	check(game.player.visual.animation == "jump", "actual jump animation")
	game.player._release_jump()
	await wait_frames(25)
	var x0: float = game.player.position.x
	game._pause_run()
	await wait_frames(6)
	check(absf(game.player.position.x - x0) < 0.01 and paused, "pause stops game motion")
	check(await press_text(game, "Продолжить"), "resume button")
	check(not paused and game.status == "running", "resume unpauses")

	# Start again from chapter entrance to avoid interrupted introductory jump influencing collection.
	gd.configure_run("story", 0, true)
	game._change("res://scenes/main.tscn")
	await wait_frames(4)
	for chapter in gd.LEVELS.size():
		game = current_scene
		if game.status == "dialogue":
			await press_text(game, "Пропустить")
		var cap := 14000
		for n in cap:
			if game.status == "dialogue":
				await press_text(game, "Пропустить")
			if game.status == "result" or game.status == "failed":
				break
			if game.status == "running":
				steer()
			await wait_frames(1)
		check(game.status == "result" and game.delivered == 4, "chapter %d complete through live physics, all 4 delivery gates (score %d, stamps %d, health %d)" % [chapter+1,game.score,game.stamps,game.hearts])
		if failed:
			print("Failure state: ", game.status, " x=",game.player.position.x," bag=",game.bag," delivered=",game.delivered)
			quit(1)
			return
		check(absf(game._campaign_elapsed-180.0)<0.04 and game.mail_collected==16,"chapter %d exactly 180 active seconds and all 16 letters"%[chapter+1])
		check(game.speed>=299.9 and game.speed<=300.1,"chapter %d normal 180→300 speed ramp"%[chapter+1])
		check(gd.medals[chapter] > 0 and gd.records[chapter] > 0, "chapter %d score/medal saved" % (chapter+1))
		check(gd.quest_medals[chapter], "chapter %d optional objective completed" % (chapter+1))
		if chapter < gd.LEVELS.size()-1:
			check(await press_text(game, "Дальше"), "next chapter button")
			await wait_frames(8)

	# End result enters endless mode, verifies live score and then real collision.
	check(await press_text(game, "Новый маршрут"), "campaign end opens endless route")
	await wait_frames(30)
	game = current_scene
	check(game._endless and game.status == "running", "endless running")
	for n in 2000:
		if game.status != "running": break
		steer()
		await wait_frames(1)
	check(game.score > 0 and game.stamps > 0 and game.delivered > 0, "endless letters + stamps + delivery")
	var prev: int = game.score
	game.hearts = 1
	for n in 750:
		if game.status == "failed": break
		await wait_frames(1)
	check(game.status == "failed", "obstacle collision ends last heart")
	check(gd.endless_best >= prev, "endless record saved")
	check(await press_text(game, "Главное меню"), "failed screen returns menu")
	await wait_frames(4)
	gd.load_save()
	check(gd.unlocked == 9 and gd.medals[9] > 0 and gd.endless_best >= prev, "save restores progression, medals, endless record")
	check(gd.total_deliveries >= 40 and gd.xp > 2000 and gd.rank() >= 4, "experience, route progress and rank rewards retained")
	# A deliberately missed gate must fail without recording completion and permit retry.
	gd.configure_run("story", 0, true)
	change_scene_to_file("res://scenes/main.tscn")
	await wait_frames(5)
	game = current_scene
	game.player.position.x = game._goals[0]
	game._campaign_elapsed=45.0
	game.bag = 3
	game._check_gate()
	check(game.delivered == 1, "checkpoint records first successful delivery")
	if game.status=="dialogue": await press_text(game,"Пропустить")
	var checkpoint_x: float = game._checkpoint.x
	var checkpoint_score: int = game._checkpoint.score
	game.player.position.x = game._goals[1]
	game._campaign_elapsed=90.0
	game.bag = 0
	game._check_gate()
	check(game.status == "failed" and game.delivered == 1, "insufficient letters fails next gate, no duplicate delivery")
	check(await press_text(game, "С контрольной точки"), "checkpoint retry button")
	check(game.status == "running" and game.delivered == 1 and game.score == checkpoint_score and absf(game.player.position.x - checkpoint_x) < 16.0, "checkpoint restores score, restored destination and position")
	var saved_seed: int = gd.run_seed
	var saved_pos: float = gd.route_checkpoint.x
	game._return_to_menu()
	await wait_frames(4)
	gd.load_save()
	check(gd.can_resume(0), "checkpoint persisted to local save")
	gd.configure_run("story",0,false,true)
	change_scene_to_file("res://scenes/main.tscn")
	await wait_frames(5)
	game = current_scene
	check(game.delivered==1 and gd.run_seed == saved_seed and absf(game.player.position.x-saved_pos)<20, "resume exact seeded route from persisted checkpoint")
	for i in 3:
		gd.route_difficulty = i
		check(gd.max_health() == [4,3,2][i], "difficulty %d health model" % i)
	gd.difficulty = 1
	gd.route_difficulty = 1
	game._stop_audio()
	game._return_to_menu()
	await wait_frames(10)
	# Let the real audio backend drain short SFX while fixed-FPS gameplay tests run rapidly.
	var music := root.get_node_or_null("MusicManager")
	if music != null and music.has_method("stop_for_exit"): music.stop_for_exit()
	OS.delay_msec(400)
	await wait_frames(10)
	quit(1 if failed else 0)


func steer() -> void:
	var nearest: Node2D = null
	var nearest_dx := INF
	var duck := false
	for obs in get_nodes_in_group("obstacles"):
		var dx: float = obs.position.x - game.player.position.x
		if obs.kind in [6,7] and dx > -48.0 and dx < 120.0:
			duck = true
		elif obs.kind not in [6,7] and dx > 0 and dx < nearest_dx:
			nearest_dx = dx
			nearest = obs
	game.player.set_crouch(duck,"test")
	if not duck and game.player.is_on_floor() and nearest != null and nearest_dx < game.speed*0.30:
		game.player.request_jump()
