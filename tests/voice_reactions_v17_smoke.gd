extends SceneTree
## Exercise the same running scene and its actual hit event callback. The
## invulnerability guard, pause, scene switch, and final death use one player.
const Lines := preload("res://scripts/core/voice_reactions.gd")
var fails := 0
var checks := 0
var data: Node
var game: Node

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		push_error("VOICE17: "+msg)
		fails += 1

func _start_endless() -> void:
	data.configure_run("endless")
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	await process_frame
	game = current_scene

func _run() -> void:
	data = root.get_node("GameData")
	data.difficulty = 0
	data.voice_volume = 1.0
	data.subtitles = true
	data.apply_audio()
	await _start_endless()
	check(game.status=="running" and game.hearts==4,"enter live easy endless run")
	var seen: Dictionary = {}
	for i in 3:
		game._invulnerability = 0.0
		game._on_obstacle_hit(game.player)
		var id: String = game._run_reaction_id
		check(game.hearts==3-i and id.begins_with("game_hit_"),"nonfatal loss triggers one line")
		check(not seen.has(id),"each hit variant once per cycle")
		seen[id]=true
		check(game.voice.playing and game.voice.stream.resource_path=="res://assets/voices/%s.ogg"%id,"real clip selected and playing")
		check(game._run_reaction_caption.visible and game._run_reaction_caption.text==game._run_reaction_line,"caption matches played line")
		game._on_obstacle_hit(game.player)
		check(game.hearts==3-i and game._run_reaction_id==id,"invulnerability ignores repeat collision")
		check(not game.get_tree().paused,"no pause during hit reply")
	game._invulnerability=0.0
	game._on_obstacle_hit(game.player)
	check(game.hearts==0 and game.status=="failed" and paused,"fatal hit enters paused death modal")
	var death_id: String = game._run_reaction_id
	check(death_id.begins_with("game_death_") and game.voice.playing,"death clip starts immediately")
	check(game.voice.stream.resource_path=="res://assets/voices/%s.ogg"%death_id,"one speech player preempts old hit")
	var cap: Label = game.chrome.find_child("SakuraDeathCaption",true,false)
	check(cap!=null and cap.text==game._run_reaction_line,"death caption is exact")
	game._on_obstacle_hit(game.player)
	check(game._run_reaction_id==death_id and game.hearts==0,"no extra voice after death")
	game._return_to_menu()
	await process_frame
	await process_frame
	check(not is_instance_valid(game),"leaving game frees the old speech player")
	data.voice_volume=0.0
	data.subtitles=false
	data.apply_audio()
	await _start_endless()
	game._on_obstacle_hit(game.player)
	check(not game.voice.playing and game.voice.stream==null,"muted hit does not play")
	check(game._run_reaction_caption.visible,"muted hit still has accessible caption")
	game._pause_run()
	check(game._run_reaction_id.is_empty() and not game._run_reaction_caption.visible,"pause clears reactions")
	game._resume_run()
	game.hearts=1
	game._invulnerability=0.0
	game._on_obstacle_hit(game.player)
	check(not game.voice.playing and game.chrome.find_child("SakuraDeathCaption",true,false)!=null,"muted death has caption")
	game._return_to_menu()
	await process_frame
	await process_frame
	# Story gate failure isn't death and must never claim the lives ran out.
	data.configure_run("story",0,true)
	change_scene_to_file("res://scenes/main.tscn")
	await process_frame
	await process_frame
	game=current_scene
	game._fail(true)
	check(game._run_reaction_id.is_empty() and not game.voice.playing and game.chrome.find_child("SakuraDeathCaption",true,false)==null,"missing letters unaffected")
	game._return_to_menu()
	await process_frame
	await process_frame
	# The selector covers all death variants within a cycle, and refill
	# never repeats the previous line; route RNG is independent.
	var chooser := Lines.new()
	var deaths: Dictionary={}
	var previous := ""
	for i in 9:
		var row: Dictionary=chooser.next_line("death",Lines.DEATH)
		check(row.id != previous,"no immediate death variant repeat")
		previous=row.id
		if i<4: deaths[row.id]=true
	check(deaths.size()==4,"all four death replies")
	root.get_node("MusicManager").stop_for_exit()
	await create_timer(.35).timeout
	print("VOICE17: ", "PASS" if fails==0 else "FAIL", " (", checks, " checks, ", fails, " failures)")
	quit(fails)
