extends Camera2D

var alvos: Array[Node2D] = []

var zoom_min: float = 1.0
@export var zoom_extra: float = 0.35
@export var margem: Vector2 = Vector2(120, 100)
@export var margem_segura_mapa: Vector2 = Vector2(12, 12)
@export var suavizacao_pos: float = 6.0
@export var suavizacao_zoom: float = 4.0
var modo_manual: bool = false
var _critico_id := 0
var _critico_tween: Tween
var _limites_mapa := Rect2()
var _tem_limites_mapa := false

func definir_mapa(limites: Rect2) -> void:
	var recuo := Vector2(
		minf(margem_segura_mapa.x, limites.size.x * 0.2),
		minf(margem_segura_mapa.y, limites.size.y * 0.2)
	)
	_limites_mapa = Rect2(limites.position + recuo, limites.size - recuo * 2.0)
	_tem_limites_mapa = _limites_mapa.size.x > 0.0 and _limites_mapa.size.y > 0.0
	if not _tem_limites_mapa:
		return
	limit_left = floori(_limites_mapa.position.x)
	limit_top = floori(_limites_mapa.position.y)
	limit_right = ceili(_limites_mapa.end.x)
	limit_bottom = ceili(_limites_mapa.end.y)

	var tela := get_viewport_rect().size
	# A camera nao pode mostrar mais mundo do que o mapa em nenhum eixo.
	zoom_min = maxf(tela.x / _limites_mapa.size.x, tela.y / _limites_mapa.size.y) * 1.02
	zoom = Vector2(zoom_min, zoom_min)
	global_position = _limitar_posicao(global_position, zoom_min)

func _limitar_posicao(posicao: Vector2, zoom_atual: float) -> Vector2:
	if not _tem_limites_mapa:
		return posicao
	var fator_zoom := maxf(zoom_atual, 0.001)
	var meia_tela_mundo := get_viewport_rect().size / (2.0 * fator_zoom)
	var limite_min := _limites_mapa.position + meia_tela_mundo
	var limite_max := _limites_mapa.end - meia_tela_mundo
	if limite_min.x > limite_max.x:
		limite_min.x = _limites_mapa.get_center().x
		limite_max.x = limite_min.x
	if limite_min.y > limite_max.y:
		limite_min.y = _limites_mapa.get_center().y
		limite_max.y = limite_min.y
	return Vector2(clampf(posicao.x, limite_min.x, limite_max.x), clampf(posicao.y, limite_min.y, limite_max.y))

func definir_alvos(lista: Array) -> void:
	alvos.clear()
	for a in lista:
		alvos.append(a)

func _process(delta: float) -> void:
	if modo_manual:
		return
	alvos = alvos.filter(func(a): return is_instance_valid(a))
	if alvos.is_empty():
		return

	var rect := Rect2(alvos[0].global_position, Vector2.ZERO)
	for a in alvos:
		rect = rect.expand(a.global_position)
	rect = rect.grow_individual(margem.x, margem.y, margem.x, margem.y)

	global_position = global_position.lerp(rect.get_center(), 1.0 - exp(-suavizacao_pos * delta))

	var tela := get_viewport_rect().size
	var zoom_necessario := minf(tela.x / rect.size.x, tela.y / rect.size.y)
	zoom_necessario = clampf(zoom_necessario, zoom_min, zoom_min * (1.0 + zoom_extra))

	var z := lerpf(zoom.x, zoom_necessario, 1.0 - exp(-suavizacao_zoom * delta))
	zoom = Vector2(z, z)
	global_position = _limitar_posicao(global_position, z)

func focar(pos: Vector2, zoom_alvo: float, duracao: float) -> void:
	modo_manual = true
	var posicao_limitada := _limitar_posicao(pos, zoom_alvo)
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(self, "global_position", posicao_limitada, duracao)
	t.tween_property(self, "zoom", Vector2(zoom_alvo, zoom_alvo), duracao)
	await t.finished

func liberar() -> void:
	modo_manual = false

func destacar_critico(posicao: Vector2, duracao: float = 0.85) -> void:
	_critico_id += 1
	var id_atual := _critico_id
	if _critico_tween != null and _critico_tween.is_running():
		_critico_tween.kill()
	modo_manual = true
	var zoom_alvo := minf(maxf(zoom.x * 1.24, zoom_min), zoom_min * (1.0 + zoom_extra))
	var posicao_limitada := _limitar_posicao(posicao, zoom_alvo)
	_critico_tween = create_tween().set_parallel(true).set_ignore_time_scale(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_critico_tween.tween_property(self, "global_position", posicao_limitada, 0.18)
	_critico_tween.tween_property(self, "zoom", Vector2(zoom_alvo, zoom_alvo), 0.18)
	await get_tree().create_timer(0.19, true, false, true).timeout
	if id_atual != _critico_id:
		return
	await get_tree().create_timer(duracao, true, false, true).timeout
	if id_atual == _critico_id:
		modo_manual = false
