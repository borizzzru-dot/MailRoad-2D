extends Node2D
## A few original pixel decorations on a dedicated canvas.
## Never modifies time, physics or global RNG. No particles at reduced motion.

var chapter: int = 1
var _positions := PackedVector2Array()
var _velocity := PackedVector2Array()
var _phase := PackedFloat32Array()
var _elapsed := 0.0

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 14130 + chapter
	# Low overdraw: spring petals, leaves, drifting river mist or evening lights.
	var count := 18 if chapter in [2, 8] else 8 if chapter in [3, 7, 10] else 12
	for i in range(count):
		_positions.append(Vector2(rng.randf_range(0, 480), rng.randf_range(42, 208)))
		var evening := chapter in [4, 8]
		var watery := chapter in [3, 7, 10]
		var sx := rng.randf_range(-5, 3) if evening else rng.randf_range(-12, -5)
		var sy := rng.randf_range(-1, 3) if watery or evening else rng.randf_range(8, 17)
		_velocity.append(Vector2(sx, sy))
		_phase.append(rng.randf_range(0.0, TAU))

func _process(delta: float) -> void:
	_elapsed += delta
	for i in range(_positions.size()):
		var p := _positions[i]
		p += (_velocity[i] + Vector2(sin(_elapsed * 1.4 + _phase[i]) * 3.5, 0)) * delta
		p.x = fposmod(p.x, 480.0)
		p.y = fposmod(p.y - 42.0, 173.0) + 42.0
		_positions[i] = p
	queue_redraw()

func _draw() -> void:
	for i in range(_positions.size()):
		var p := _positions[i].floor()
		if chapter == 2:
			var c := Color(1, 0.74, 0.83, 0.82)
			draw_rect(Rect2(p, Vector2(2, 1)), c)
			draw_rect(Rect2(p + Vector2(1, 1), Vector2(2, 1)), Color(0.95, 0.50, 0.66, 0.8))
		elif chapter in [3, 7, 10]:
			draw_rect(Rect2(p, Vector2(5, 1)), Color(0.8, 0.92, 0.96, 0.26))
		elif chapter in [4, 8]:
			var alpha := 0.25 + 0.4 * (0.5 + 0.5 * sin(_elapsed * 1.8 + _phase[i]))
			draw_rect(Rect2(p, Vector2.ONE), Color(1.0, 0.86, 0.49, alpha))
			if chapter == 8 and i % 3 == 0:
				draw_rect(Rect2(p + Vector2(1, 0), Vector2.ONE), Color(1.0, 0.73, 0.58, alpha * 0.67))
		else:
			draw_rect(Rect2(p, Vector2(2, 1)), Color(0.85, 0.95, 0.57, 0.65))
			draw_rect(Rect2(p + Vector2(1, 1), Vector2.ONE), Color(0.5, 0.73, 0.42, 0.5))
