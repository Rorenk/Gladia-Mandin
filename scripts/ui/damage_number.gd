extends Node2D
class_name DamageNumber

@export_range(0.2, 2.0, 0.05) var duration: float = 0.8
@export_range(8.0, 80.0, 1.0) var arc_height: float = 30.0
@export_range(0.0, 30.0, 1.0) var horizontal_drift: float = 10.0

@onready var label: Label = $Label

var _elapsed := 0.0
var _origin := Vector2.ZERO
var _drift_direction := 1.0

func configure(amount: int, category: String = "normal") -> void:
	label.text = str(amount)
	match category:
		"critico":
			label.add_theme_color_override("font_color", Color("#ff4b4b"))
		"knockback":
			label.add_theme_color_override("font_color", Color("#b8bec9"))
		_:
			label.add_theme_color_override("font_color", Color("#ffd147"))
	_origin = global_position
	_drift_direction = -1.0 if randf() < 0.5 else 1.0

func _process(delta: float) -> void:
	_elapsed += delta
	var progress := clampf(_elapsed / maxf(duration, 0.01), 0.0, 1.0)
	var drop := 12.0 * progress
	var arc := -4.0 * arc_height * progress * (1.0 - progress) + drop
	global_position = _origin + Vector2(_drift_direction * horizontal_drift * progress, arc)
	label.modulate.a = 1.0 - smoothstep(0.4, 1.0, progress)
	if progress >= 1.0:
		queue_free()
