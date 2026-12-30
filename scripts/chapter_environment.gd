extends RefCounted
## Visual-only district setup. Keeps the original 480×270 viewport and actors intact.
## The gameplay scene remains responsible for pause, scores, collision and weather.

const AmbientParticles := preload("res://scripts/district_particles.gd")

static func apply_to(main: Node, chapter: int, reduce_motion: bool = false) -> void:
	var district := clampi(chapter, 1, 10)
	var root := main.get_node_or_null("ParallaxBackground")
	if root == null:
		return
	var layers := [
		["SkyLayer/Sky", "sky", Vector2.ZERO, 0],
		["SkyLayer/Sun", "sun", Vector2.ZERO, 0],
		["HighCloudsLayer/Clouds", "high_clouds", Vector2(0, 4), 90],
		["CloudsLayer/Clouds", "clouds", Vector2(0, 14), 90],
		["StormCloudsLayer/Clouds", "storm_clouds", Vector2.ZERO, 90],
		["HillsLayer/Hills", "hills", Vector2(0, 80), 160],
		["NearLayer/Near", "near", Vector2(0, 80), 160],
		["GroundLayer/Ground", "ground", Vector2(0, 240), 30],
	]
	for layer: Array in layers:
		var node := root.get_node_or_null(layer[0]) as Sprite2D
		if node == null:
			continue
		var path := "res://assets/districts/c%d/%s.png" % [district, layer[1]]
		if not ResourceLoader.exists(path):
			continue
		var tex := load(path) as Texture2D
		if tex == null:
			continue
		node.texture = tex
		node.position = layer[2]
		node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var h: int = layer[3]
		node.region_enabled = h > 0
		if h > 0:
			node.region_rect = Rect2(0, 0, tex.get_width(), tex.get_height())
			# Match mirroring to each complete authored wide strip. Repeating at
			# the old 480px width would overlap buildings and cut off scenery.
			var parallax := node.get_parent() as ParallaxLayer
			if parallax != null:
				parallax.motion_mirroring = Vector2(tex.get_width(), 0)
			node.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		if node.get_script() != null and layer[0] in [
			"HighCloudsLayer/Clouds", "CloudsLayer/Clouds", "StormCloudsLayer/Clouds"
		]:
			var rate := 3.0 if layer[1] == "high_clouds" else 5.8 if layer[1] == "clouds" else 4.3
			if district in [3, 7, 10]:
				rate *= 1.5
			node.set("scroll_speed", 0.0 if reduce_motion else rate)
	var canvas := main.get_node_or_null("WeatherCanvas")
	if canvas != null:
		var old := canvas.get_node_or_null("DistrictDecor")
		if old != null:
			canvas.remove_child(old)
			old.queue_free()
		if not reduce_motion:
			var particles := Node2D.new()
			particles.name = "DistrictDecor"
			particles.set_script(AmbientParticles)
			particles.chapter = district
			particles.process_mode = Node.PROCESS_MODE_PAUSABLE
			# Canvas layer -1: behind player, before score HUD.
			canvas.add_child(particles)
