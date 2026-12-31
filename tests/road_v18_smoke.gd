extends SceneTree
const Road := preload("res://scripts/core/raised_road.gd")
var gd: Node
var game: Node
var failed:=false
func _initialize() -> void: call_deferred("_run")
func check(ok: bool, title: String) -> void:
	if ok: print("OK: ",title)
	else:
		failed=true
		push_error(title)
func frames(count:int) -> void:
	for n in count:
		await physics_frame
		await process_frame
func hazard(kind: int, dx: float, feint: bool=false) -> Node:
	game._spawn_entry({"kind":"hazard","x":game.player.position.x+dx,"obstacle":kind,"feint":feint})
	return game.objects.get_child(-1)
func run_level(diff:int) -> void:
	gd.difficulty=diff
	gd.configure_run("story",0,true)
	change_scene_to_file("res://scenes/main.tscn")
	await frames(6)
	game=current_scene
	game._entry_index=game._entries.size()
	for node in game.objects.get_children():
		game.objects.remove_child(node)
		node.queue_free()
func _run() -> void:
	gd=root.get_node("GameData")
	await run_level(1)
	check(is_zero_approx(game._rise(985)),"normal mode remains flat")
	var hp:int=game.hearts
	var bird:=hazard(7,170,true)
	await frames(45)
	check(bird.visual.scale==Vector2(0.5,0.5) and bird.shape_node.disabled,"half size warning bird has no collider")
	await frames(34)
	check(game.hearts==hp and not bird.hit_player and game.safe_ducks==0,"feint cannot injure or credit dodge")
	var puddle:=hazard(4,55)
	await frames(18)
	check(game._slip>0 and game._slip_shift>0 and puddle._spray>0 and game.hearts==hp,"puddle starts harmless forward slide and spray")
	await frames(52)
	check(is_zero_approx(game._slip_shift) and absf(game.player.position.x-80-gd.campaign_distance_at(game._campaign_elapsed))<2.0,"slip rejoins exact active clock")
	var board:=hazard(8,165)
	await frames(3)
	var before:float=board.position.x
	await frames(17)
	check(before>board.position.x and board._wheel>0,"skateboard rolls towards player")
	await frames(47)
	check(game.hearts==hp-1 and board.hit_player,"board contact only once")
	game._stop_audio()
	await run_level(2)
	var raised:=0
	var worst:=0.0
	var top:=1000.0
	for i in 565:
		await frames(1)
		var foot:float=game.player.position.y+18
		worst=maxf(worst,absf(foot-240-Road.rise(game.player.position.x)))
		top=minf(foot,top)
		if foot<238: raised+=1
	check(worst<1.0 and top<212 and raised>100 and raised<215 and game.player.position.y>221,"short hard hill and descent return to flat, no floating")
	game._campaign_elapsed=89
	await frames(95)
	var music:=root.get_node("MusicManager")
	check(music.player.pitch_scale>1.06 and music.player.pitch_scale<=1.161 and game.voice.pitch_scale==1.0,"music accelerates, speech unaltered")
	game._pause_run()
	await frames(115)
	check(music.player.pitch_scale<1.01,"pause returns to calm tempo")
	game._resume_run()
	game._stop_audio()
	music.stop_for_exit()
	OS.delay_msec(450)
	await frames(4)
	quit(1 if failed else 0)
