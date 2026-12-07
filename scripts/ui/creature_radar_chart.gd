extends Control
class_name CreatureRadarChart

const STAT_NAMES := ["HP", "ATQ", "DEF", "VEL", "SORTE"]
const STAT_FIELDS := ["creature_max_hp", "creature_attack", "creature_defense", "creature_speed", "creature_luck"]

@export var compact := false
@export var background_color := Color(0, 0, 0, 0)
@export var grid_color := Color("#817b9b99")
@export var chart_color := Color("#ffca44")

var creature: CreatureResource
var _catalog_maxima: Array[float] = []
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_catalog_maxima = _load_catalog_limits()
	queue_redraw()

func set_creature(value: CreatureResource) -> void:
	creature = value
	queue_redraw()

func _load_catalog_limits() -> Array[float]:
	var maxima: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0]
	var resource_paths: Array[String] = []
	_collect_creature_resources("res://resources/creatures/", resource_paths)
	for resource_path in resource_paths:
		var resource_text := FileAccess.get_file_as_string(resource_path)
		if resource_text.is_empty():
			continue
		for i in STAT_FIELDS.size():
			var value_regex := RegEx.new()
			value_regex.compile("(?m)^" + STAT_FIELDS[i] + "\\s*=\\s*(-?[0-9]+)")
			var match_value := value_regex.search(resource_text)
			if match_value != null:
				maxima[i] = maxf(maxima[i], float(match_value.get_string(1)))
	return maxima

func _collect_creature_resources(folder: String, paths: Array[String]) -> void:
	var directory := DirAccess.open(folder)
	if directory == null:
		return
	for file_name in directory.get_files():
		if file_name.ends_with(".tres"):
			paths.append(folder.path_join(file_name))
	for subfolder in directory.get_directories():
		_collect_creature_resources(folder.path_join(subfolder) + "/", paths)

func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var center := Vector2(size.x * 0.5, size.y * 0.47)
	var radius := minf(size.x, size.y) * 0.265
	if background_color.a > 0.0:
		draw_circle(center, radius + 4.0, background_color)
		draw_arc(center, radius + 4.0, 0.0, TAU, 48, Color("#766246bb"), 1.0, true)
	var axis_directions: Array[Vector2] = []
	for i in STAT_NAMES.size():
		var angle := -PI * 0.5 + TAU * float(i) / float(STAT_NAMES.size())
		axis_directions.append(Vector2(cos(angle), sin(angle)))
	for division in range(1, 5):
		var ring: PackedVector2Array = []
		for direction in axis_directions:
			ring.append(center + direction * radius * float(division) / 4.0)
		ring.append(ring[0])
		draw_polyline(ring, grid_color, 0.9, true)
	for direction in axis_directions:
		draw_line(center, center + direction * radius, grid_color, 0.9, true)
	if creature == null:
		return
	var values := _values_for_creature()
	var points: PackedVector2Array = []
	for i in values.size():
		var ratio := clampf(values[i] / _catalog_maxima[i], 0.0, 1.0)
		points.append(center + axis_directions[i] * radius * ratio)
	draw_colored_polygon(points, Color(chart_color, 0.28))
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, chart_color, 2.0, true)
	var font := ThemeDB.fallback_font
	var font_size := 8 if compact else 9
	var label_width := minf(44.0, size.x * 0.48)
	for i in values.size():
		draw_circle(points[i], 2.2, chart_color)
		var label_position := center + axis_directions[i] * (radius + 12.0)
		var label := "%s %d" % [STAT_NAMES[i], roundi(values[i])]
		var alignment := HORIZONTAL_ALIGNMENT_LEFT
		var text_position := Vector2(0.0, label_position.y + 4.0)
		match i:
			0:
				alignment = HORIZONTAL_ALIGNMENT_CENTER
				text_position = Vector2(center.x - label_width * 0.5, label_position.y - 1.0)
			1:
				alignment = HORIZONTAL_ALIGNMENT_RIGHT
				text_position = Vector2(size.x - label_width, label_position.y + 4.0)
			2:
				alignment = HORIZONTAL_ALIGNMENT_RIGHT
				text_position = Vector2(size.x - label_width, label_position.y + 7.0)
			3:
				text_position = Vector2(0.0, label_position.y + 7.0)
			4:
				text_position = Vector2(0.0, label_position.y - 1.0)
		draw_string(font, text_position, label, alignment, label_width, font_size, Color("#f4f1ff"))

func _values_for_creature() -> Array[float]:
	return [
		float(creature.creature_max_hp),
		float(creature.creature_attack),
		float(creature.creature_defense),
		float(creature.creature_speed),
		float(creature.creature_luck),
	]
