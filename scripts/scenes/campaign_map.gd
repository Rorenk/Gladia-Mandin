extends Control
class_name CampaignMap

## Pontos de cada etapa no viewport 640 x 360. Podem ser editados no Inspector.
@export var stage_positions: Array[Vector2] = [
	Vector2(90, 278), Vector2(205, 218), Vector2(320, 262),
	Vector2(430, 175), Vector2(548, 100),
]

const COR_FUNDO := Color("#110b28")
const COR_CAMINHO := Color("#7b6c87", 0.62)
const COR_CONCLUIDA := Color("#8bb697", 0.72)
const COR_DESTAQUE := Color("#ffc944")

var _route_curve := Curve2D.new()
var _stage_offsets: Array[float] = []
var _player_marker: AnimatedSprite2D
var _enemy_markers: Array[AnimatedSprite2D] = []
var _sprite_toggle_timer := 0.0
var _alternate_sprite_frame := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_route_curve()
	_build_stage_markers()
	_build_player_marker()
	queue_redraw()
	_animate_progress()

func _process(delta: float) -> void:
	_sprite_toggle_timer -= delta
	if _sprite_toggle_timer > 0.0:
		return
	_sprite_toggle_timer = 0.45
	_alternate_sprite_frame = 1 - _alternate_sprite_frame
	if _player_marker != null:
		_set_sprite_frame(_player_marker, _alternate_sprite_frame)
	var progresso := clampi(GameState.batalhas_concluidas, 0, GameState.TOTAL_BATALHAS_CAMPANHA)
	for i in _enemy_markers.size():
		if i >= progresso:
			_set_sprite_frame(_enemy_markers[i], _alternate_sprite_frame)

func _build_route_curve() -> void:
	_route_curve.clear_points()
	_stage_offsets.clear()
	if stage_positions.size() != GameState.TOTAL_BATALHAS_CAMPANHA:
		push_error("O mapa da campanha precisa de cinco etapas configuradas.")
		return

	var points: Array[Vector2] = [stage_positions[0] + Vector2(-55.0, 48.0)]
	points.append_array(stage_positions)
	for i in range(points.size()):
		var incoming := Vector2.ZERO
		var outgoing := Vector2.ZERO
		if i > 0:
			incoming = (points[i - 1] - points[i]) * 0.28
		if i < points.size() - 1:
			outgoing = (points[i + 1] - points[i]) * 0.28
		_route_curve.add_point(points[i], incoming, outgoing)

	for point in stage_positions:
		_stage_offsets.append(_route_curve.get_closest_offset(point))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COR_FUNDO)
	var length := _route_curve.get_baked_length()
	if length <= 0.0:
		return
	var progresso := clampi(GameState.batalhas_concluidas, 0, GameState.TOTAL_BATALHAS_CAMPANHA)
	var offset_concluido := 0.0
	if progresso > 0 and _stage_offsets.size() >= progresso:
		offset_concluido = _stage_offsets[progresso - 1]

	var offset := 0.0
	while offset <= length:
		var cor := COR_CONCLUIDA if offset <= offset_concluido else COR_CAMINHO
		draw_circle(_route_curve.sample_baked(offset), 1.7, cor)
		offset += 9.0

	if progresso < GameState.TOTAL_BATALHAS_CAMPANHA and stage_positions.size() > progresso:
		draw_arc(stage_positions[progresso], 21.0, 0.0, TAU, 36, COR_DESTAQUE, 1.5, true)
	else:
		draw_arc(stage_positions.back(), 21.0, 0.0, TAU, 36, COR_DESTAQUE, 1.5, true)

func _build_stage_markers() -> void:
	var progresso := clampi(GameState.batalhas_concluidas, 0, GameState.TOTAL_BATALHAS_CAMPANHA)
	for i in range(GameState.TOTAL_BATALHAS_CAMPANHA):
		var encontro: Array[CreatureResource] = GameState.obter_encontro_campanha(i)
		for j in encontro.size():
			var inimigo := encontro[j]
			var retrato := AnimatedSprite2D.new()
			retrato.sprite_frames = inimigo.creature_sprite_sheet
			var deslocamento_x := (float(j) - float(encontro.size() - 1) * 0.5) * 18.0
			retrato.position = stage_positions[i] + Vector2(deslocamento_x, -24.0)
			retrato.scale = Vector2.ONE * (0.82 if i == progresso else 0.68)
			retrato.z_index = 1
			if i < progresso:
				retrato.modulate = COR_CONCLUIDA
				_set_sprite_frame(retrato, 3)
			elif i > progresso:
				retrato.modulate = Color(0.55, 0.52, 0.62, 0.48)
				_set_sprite_frame(retrato, 0)
			else:
				_set_sprite_frame(retrato, 0)
			_enemy_markers.append(retrato)
			add_child(retrato)

		var numero := Label.new()
		numero.text = str(i + 1)
		numero.position = stage_positions[i] + Vector2(-6.0, 10.0)
		numero.size = Vector2(12.0, 12.0)
		numero.add_theme_font_size_override("font_size", 7)
		numero.add_theme_color_override("font_color", Color(COR_DESTAQUE, 0.7) if i == progresso else Color(0.82, 0.76, 0.86, 0.55))
		numero.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		numero.z_index = 2
		add_child(numero)

func _build_player_marker() -> void:
	if GameState.creature_escolhida == null or GameState.creature_escolhida.creature_sprite_sheet == null:
		return
	_player_marker = AnimatedSprite2D.new()
	_player_marker.sprite_frames = GameState.creature_escolhida.creature_sprite_sheet
	_player_marker.scale = Vector2.ONE * 0.9
	_player_marker.z_index = 5
	_set_sprite_frame(_player_marker, 0)
	add_child(_player_marker)

func _animate_progress() -> void:
	if _player_marker == null or _stage_offsets.size() != GameState.TOTAL_BATALHAS_CAMPANHA:
		await get_tree().create_timer(2.0).timeout
		GameState.continuar_do_mapa_campanha()
		return

	var progresso := clampi(GameState.batalhas_concluidas, 0, GameState.TOTAL_BATALHAS_CAMPANHA)
	var inicio: float
	var destino: float
	if progresso >= GameState.TOTAL_BATALHAS_CAMPANHA:
		# The campaign is complete; keep the marker at the final stage.
		inicio = _stage_offsets.back()
		destino = inicio
	else:
		inicio = 0.0 if progresso == 0 else _stage_offsets[progresso - 1]
		destino = _stage_offsets[progresso]
	_player_marker.position = _route_curve.sample_baked(inicio)
	var tween := create_tween()
	tween.tween_method(_mover_marcador, inicio, destino, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tween.finished
	await get_tree().create_timer(2.0).timeout
	GameState.continuar_do_mapa_campanha()

func _mover_marcador(offset: float) -> void:
	_player_marker.position = _route_curve.sample_baked(offset)

func _set_sprite_frame(sprite: AnimatedSprite2D, frame_index: int) -> void:
	var frames := sprite.sprite_frames
	if frames == null:
		return
	var animation: StringName = &"default"
	if not frames.has_animation(animation):
		var available := frames.get_animation_names()
		if available.is_empty():
			return
		animation = StringName(available[0])
	var frame_count := frames.get_frame_count(animation)
	if frame_count <= 0:
		return
	sprite.stop()
	sprite.animation = animation
	sprite.frame = clampi(frame_index, 0, frame_count - 1)
