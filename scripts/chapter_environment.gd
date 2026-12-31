extends RefCounted
## Visual-only district setup. During endless play each existing parallax
## sprite blends old/new textures at the same UV (including drifting cloud
## offsets). No overlay covers actors or HUD; no extra viewport or scene copy.

const AmbientParticles := preload("res://scripts/district_particles.gd")
const Daylight := preload("res://scripts/daylight.gd")
const CrossfadeShader := preload("res://assets/shaders/district_crossfade.gdshader")
const BLEND_NODE := "DistrictTransition"
const DISTRICT_META := "district_visual_id"
const LAYERS := [
	["SkyLayer/Sky", "sky", Vector2.ZERO, 0],
	["SkyLayer/Sun", "sun", Vector2.ZERO, 0],
	["HighCloudsLayer/Clouds", "high_clouds", Vector2(0, 4), 90],
	["CloudsLayer/Clouds", "clouds", Vector2(0, 14), 90],
	["StormCloudsLayer/Clouds", "storm_clouds", Vector2.ZERO, 90],
	["HillsLayer/Hills", "hills", Vector2(0, 80), 160],
	["NearLayer/Near", "near", Vector2(0, 80), 160],
	["GroundLayer/Ground", "ground", Vector2(0, 240), 30],
]

class BlendState extends Node:
	signal finished
	var entries: Array[Dictionary] = []
	var outgoing: Node2D
	var incoming: Node2D
	var elapsed := 0.0
	var duration := 2.8
	var progress := 1.0
	var active := false
	var target := 0
	var pending: Array = []

	func begin(next_entries: Array[Dictionary], old_decor: Node2D, new_decor: Node2D, seconds: float, next_district: int) -> void:
		entries.assign(next_entries)
		outgoing = old_decor
		incoming = new_decor
		duration = maxf(0.15, seconds)
		elapsed = 0.0
		progress = 0.0
		target = next_district
		active = true
		if is_instance_valid(incoming):
			# Weather controls modulate.a; the independent crossfade factor
			# lives in self_modulate, so both effects compose together.
			incoming.self_modulate.a = 0.0
		if is_instance_valid(outgoing):
			outgoing.self_modulate.a = 1.0
		set_process(true)

	func _process(delta: float) -> void:
		if not active:
			return
		elapsed = minf(duration, elapsed + maxf(0.0, delta))
		progress = smoothstep(0.0, duration, elapsed)
		for item: Dictionary in entries:
			var material: ShaderMaterial = item.material
			material.set_shader_parameter("transition_progress", progress)
		if is_instance_valid(outgoing):
			outgoing.self_modulate.a = 1.0 - progress
		if is_instance_valid(incoming):
			incoming.self_modulate.a = progress
		if elapsed >= duration:
			_finish()
			finished.emit()

	func _finish() -> void:
		# Release old texture references, restore each original material and
		# remove departing decorations. Memory/draw calls return to baseline.
		for item: Dictionary in entries:
			var sprite: Sprite2D = item.sprite
			if is_instance_valid(sprite) and sprite.material == item.material:
				sprite.material = item.original
		entries.clear()
		if is_instance_valid(outgoing):
			var parent := outgoing.get_parent()
			if parent != null:
				parent.remove_child(outgoing)
			outgoing.queue_free()
		if is_instance_valid(incoming):
			incoming.self_modulate.a = 1.0
		outgoing = null
		incoming = null
		active = false
		progress = 1.0
		set_process(false)

	func cancel() -> void:
		pending.clear()
		if active:
			_finish()


static func _make_decor(canvas: Node, district: int, reduce_motion: bool) -> Node2D:
	if canvas == null or reduce_motion:
		return null
	var particles := Node2D.new()
	particles.name = "DistrictDecor"
	particles.set_script(AmbientParticles)
	particles.chapter = district
	particles.process_mode = Node.PROCESS_MODE_PAUSABLE
	canvas.add_child(particles)
	return particles


static func _load_layers(main: Node, district: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var root := main.get_node_or_null("ParallaxBackground")
	if root == null:
		return result
	for layer: Array in LAYERS:
		var node := root.get_node_or_null(layer[0]) as Sprite2D
		if node == null:
			continue
		var path := "res://assets/districts/c%d/%s.png" % [district, layer[1]]
		if not ResourceLoader.exists(path):
			continue
		var tex := load(path) as Texture2D
		if tex != null:
			result.append({"sprite": node, "texture": tex, "layer": layer})
	return result


static func _configure_sprite(node: Sprite2D, layer: Array, tex: Texture2D, district: int, reduce_motion: bool) -> void:
	node.texture = tex
	node.position = layer[2]
	node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var h: int = layer[3]
	node.region_enabled = h > 0
	if h > 0:
		node.region_rect = Rect2(0, 0, tex.get_width(), tex.get_height())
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


static func apply_to(main: Node, chapter: int, reduce_motion: bool = false) -> void:
	# Used to populate the initial district (or explicitly reset the scene).
	var district := clampi(chapter, 1, 12)
	var state := main.get_node_or_null(BLEND_NODE) as BlendState
	if state != null:
		state.cancel()
	var items := _load_layers(main, district)
	for item: Dictionary in items:
		_configure_sprite(item.sprite, item.layer, item.texture, district, reduce_motion)
	if not items.is_empty():
		main.set_meta(DISTRICT_META, district)
		Daylight.install(main, reduce_motion)
	var canvas := main.get_node_or_null("WeatherCanvas")
	if canvas != null:
		var old := canvas.get_node_or_null("DistrictDecor")
		if old != null:
			canvas.remove_child(old)
			old.queue_free()
		_make_decor(canvas, district, reduce_motion)


static func transition_to(main: Node, chapter: int, reduce_motion: bool = false, seconds: float = 2.8) -> void:
	var district := clampi(chapter, 1, 12)
	if not main.has_meta(DISTRICT_META):
		apply_to(main, district, reduce_motion)
		return
	var state := main.get_node_or_null(BLEND_NODE) as BlendState
	if state == null:
		state = BlendState.new()
		state.name = BLEND_NODE
		# Main uses PROCESS_MODE_ALWAYS; this child explicitly pauses with play.
		state.process_mode = Node.PROCESS_MODE_PAUSABLE
		main.add_child(state)
		state.set_process(false)
		state.finished.connect(func():
			# Requests racing an active fade are coalesced, ensuring a visible
			# blend is never cut in half and never holds a third district alive.
			var queued: Array = state.pending.duplicate()
			state.pending.clear()
			if not queued.is_empty():
				transition_to(main, int(queued[0]), bool(queued[1]), float(queued[2]))
		)
	if state.active:
		state.pending = [district, reduce_motion, seconds] if district != state.target else []
		return
	if int(main.get_meta(DISTRICT_META)) == district:
		return
	var next_layers := _load_layers(main, district)
	if next_layers.size() != LAYERS.size():
		push_warning("District transition skipped: incomplete layer set")
		return
	# All shipped districts use identical dimensions per layer. Validate
	# before changing any resource so a future malformed asset cannot break
	# mirroring or flash half of a landscape.
	for item: Dictionary in next_layers:
		var sprite: Sprite2D = item.sprite
		var texture: Texture2D = item.texture
		if sprite.texture == null or sprite.texture.get_size() != texture.get_size():
			push_warning("District transition skipped: mismatched layer dimensions")
			return
	var entries: Array[Dictionary] = []
	for item: Dictionary in next_layers:
		var sprite: Sprite2D = item.sprite
		var original := sprite.material
		var blend := ShaderMaterial.new()
		blend.shader = CrossfadeShader
		blend.set_shader_parameter("departing_texture", sprite.texture)
		blend.set_shader_parameter("transition_progress", 0.0)
		# Keep the exact region_rect, position, texture repeat, mirroring and
		# current cloud script offset. Only the sampled texture changes.
		sprite.material = blend
		sprite.texture = item.texture
		entries.append({"sprite": sprite, "material": blend, "original": original})
	var canvas := main.get_node_or_null("WeatherCanvas")
	var outgoing: Node2D = null
	var incoming: Node2D = null
	if canvas != null:
		outgoing = canvas.get_node_or_null("DistrictDecor") as Node2D
		if outgoing != null:
			outgoing.name = "DistrictDecorOutgoing"
		incoming = _make_decor(canvas, district, reduce_motion)
	main.set_meta(DISTRICT_META, district)
	state.begin(entries, outgoing, incoming, seconds, district)


static func is_transitioning(main: Node) -> bool:
	var state := main.get_node_or_null(BLEND_NODE) as BlendState
	return state != null and state.active


static func transition_progress(main: Node) -> float:
	var state := main.get_node_or_null(BLEND_NODE) as BlendState
	return state.progress if state != null else 1.0
