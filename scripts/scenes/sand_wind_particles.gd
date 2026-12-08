extends Node2D

@export var area_size: Vector2 = Vector2(640.0, 368.0)
@export_range(0, 80, 1) var quantidade: int = 18
@export_range(1.0, 50.0, 1.0) var velocidade: float = 14.0

var _rng := RandomNumberGenerator.new()
var _posicoes: Array[Vector2] = []
var _velocidades: Array[float] = []
var _tamanhos: Array[float] = []
var _fases: Array[float] = []
var _tempo: float = 0.0

func _ready() -> void:
	_rng.randomize()
	for indice in range(quantidade):
		_posicoes.append(Vector2(_rng.randf_range(0.0, area_size.x), _rng.randf_range(0.0, area_size.y)))
		_velocidades.append(_rng.randf_range(velocidade * 0.55, velocidade))
		_tamanhos.append(_rng.randf_range(1.0, 2.0))
		_fases.append(_rng.randf_range(0.0, TAU))

func _process(delta: float) -> void:
	_tempo += delta
	for indice in range(_posicoes.size()):
		var posicao: Vector2 = _posicoes[indice]
		posicao.x += _velocidades[indice] * delta
		posicao.y += sin(_tempo * 1.4 + _fases[indice]) * delta * 0.35
		if posicao.x > area_size.x + 2.0:
			posicao.x = -2.0
			posicao.y = _rng.randf_range(0.0, area_size.y)
		_posicoes[indice] = posicao
	queue_redraw()

func _draw() -> void:
	for indice in range(_posicoes.size()):
		var tamanho: float = _tamanhos[indice]
		var posicao: Vector2 = _posicoes[indice].round()
		var transparencia := 0.55 if indice % 3 == 0 else 0.8
		var cor := Color(0.98, 0.84, 0.59, transparencia)
		draw_rect(Rect2(posicao, Vector2(tamanho + 1.0, tamanho)), cor)
