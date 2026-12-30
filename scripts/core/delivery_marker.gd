extends Node2D
var number := 1
var completed := false
var _mail_icon: Texture2D
var _label: Label

func _ready() -> void:
	if ResourceLoader.exists("res://assets/delivery_box.png"):
		_mail_icon = load("res://assets/delivery_box.png")
	_label = Label.new()
	_label.text = "АДРЕС %d" % number
	_label.add_theme_font_size_override("font_size", 9)
	_label.add_theme_color_override("font_color", Color("#213a4b"))
	_label.position = Vector2(-25, -62)
	_label.size = Vector2(50, 15)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)
	queue_redraw()

func set_completed(value: bool) -> void:
	completed = value
	if is_instance_valid(_label):
		_label.text = "ДОСТАВЛЕНО" if value else "АДРЕС %d" % number
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(-2, -51, 4, 51), Color("#35536b"))
	draw_rect(Rect2(-29, -64, 58, 18), Color("#f6d687"))
	draw_rect(Rect2(-29, -64, 58, 18), Color("#35465a"), false, 1.0)
	if _mail_icon:
		draw_texture_rect(_mail_icon, Rect2(-15, -38, 30, 36), false, Color("#a7e6c7") if completed else Color.WHITE)
	else:
		draw_rect(Rect2(-14, -32, 28, 22), Color("#8baab9") if completed else Color("#e9ac56"))
		draw_rect(Rect2(-14, -32, 28, 22), Color("#284b5d"), false, 1.0)
		draw_rect(Rect2(-7, -25, 14, 3), Color("#213b50"))
