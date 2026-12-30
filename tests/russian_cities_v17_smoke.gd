extends SceneTree
const Layout := preload("res://scripts/core/route_layout.gd")
var gd: Node
var failed := false
func _initialize() -> void: call_deferred("_run")
func frames(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame
func check(ok: bool,title: String) -> void:
	if not ok:
		push_error("FAIL "+title)
		failed=true
	else: print("OK "+title)
func _run() -> void:
	gd=root.get_node("GameData")
	# Simulate a real final-completion v16 save in the isolated test data home.
	var cfg:=ConfigFile.new()
	cfg.set_value("story","unlocked",7)
	for i in 8:
		cfg.set_value("story","score_%d"%i,100+i)
		cfg.set_value("story","medal_%d"%i,2)
		cfg.set_value("story","quest_%d"%i,true)
	cfg.set_value("progress","xp",1234)
	cfg.set_value("progress","deliveries",32)
	cfg.set_value("progress","stamps",47)
	cfg.set_value("game","best",901)
	cfg.set_value("settings","voice",0.0)
	cfg.save(gd.SAVE_PATH)
	gd.load_save()
	check(gd.unlocked==8,"completed v16 auto-unlocks Moscow")
	check(gd.xp==1234 and gd.total_deliveries==32 and gd.total_stamps==47 and gd.endless_best==901,"retained progress")
	for i in 8: check(gd.records[i]==100+i and gd.medals[i]==2 and gd.quest_medals[i],"preserved route %d"%(i+1))
	check(gd.records[8]==0 and gd.records[9]==0 and gd.medals[9]==0,"new records start empty")
	check(gd.LEVELS[8].name=="Москва" and gd.LEVELS[9].name=="Йошкар-Ола","named new routes")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await frames(5)
	var menu:=current_scene
	menu._show_routes()
	menu._select_map_page(2)
	var m := menu.find_child("Route9",true,false) as Button
	var y := menu.find_child("Route10",true,false) as Button
	check(m!=null and not m.disabled and y!=null and y.disabled,"third menu page opens Moscow, progression locks next")
	m.pressed.emit()
	await frames(6)
	var game:=current_scene
	check(game.status=="dialogue","Moscow opens actual introduction")
	check(game.get_node("ParallaxBackground/NearLayer/Near").texture.resource_path.contains("/c11/"),"Moscow actual pixel scenery")
	check(game.speed==180.0,"Moscow starts at 180")
	game._skip_dialogue()
	await frames(2)
	check(game.status=="running","Moscow gameplay starts")
	var mcounts := [0,0]
	for entry in game._entries:
		if entry.kind=="mail": mcounts[0]+=1
		if entry.kind=="hazard": mcounts[1]+=1
	check(mcounts[0]==16 and mcounts[1]>=60 and game._goals.size()==4,"Moscow four gates and 16 letters")
	gd.finish_route(8,450,3,true,4,3,true)
	check(gd.unlocked==9 and gd.medals[8]==3,"Moscow completion unlocks Yoshkar-Ola")
	gd.load_save()
	check(gd.unlocked==9 and gd.medals[8]==3,"new progress persists")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await frames(5)
	menu=current_scene
	menu._show_routes()
	menu._select_map_page(2)
	y=menu.find_child("Route10",true,false) as Button
	check(y!=null and not y.disabled,"Yoshkar-Ola menu enabled")
	y.pressed.emit()
	await frames(6)
	game=current_scene
	check(game.status=="dialogue","Yoshkar-Ola opens dialogue")
	check(game.get_node("ParallaxBackground/NearLayer/Near").texture.resource_path.contains("/c12/"),"Yoshkar-Ola actual scenery")
	game._skip_dialogue()
	await frames(2)
	check(game.speed>=180.0 and game._goals.size()==4 and game.status=="running","Yoshkar-Ola actual game")
	for id in [11,12]:
		for row in ["sky","sun","clouds","high_clouds","storm_clouds","hills","near","ground"]:
			var texture:=load("res://assets/districts/c%d/%s.png"%[id,row]) as Texture2D
			check(texture!=null and texture.get_width()>0,"imported "+str(id)+"/"+row)
	game._stop_audio()
	root.get_node("MusicManager").stop_for_exit()
	OS.delay_msec(450)
	await process_frame
	quit(1 if failed else 0)
