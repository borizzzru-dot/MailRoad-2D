extends Sprite2D

var scroll_speed := 60.0


func _process(delta: float) -> void:
	if region_enabled:
		var r := region_rect
		r.position.x = fposmod(r.position.x - scroll_speed * delta, float(texture.get_width()))
		region_rect = r
