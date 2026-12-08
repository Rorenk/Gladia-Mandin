class_name MapaBase
extends Node2D

const GRUPO_BARREIRA := "barreira_inquebravel"
const ESPESSURA_BARREIRA := 96.0

@export var limites: Rect2 = Rect2(0, 0, 640, 368)  

@onready var spawn_player: Marker2D = $SpawnPlayer
@onready var spawn_cpu: Marker2D = $SpawnCpu
@onready var spawn_player_dois: Marker2D = $SpawnPlayerDois
@onready var spawn_cpu_dois: Marker2D = $SpawnCpuDois

func _ready() -> void:
	_criar_barreiras_invisiveis()

## Cria 4 paredes invisiveis ao redor de `limites` para os mandinhos nao
## escaparem da arena quando os ataques destroem os tiles da borda.
## Sao um StaticBody2D comum (nao um TileMapLayer), entao o
## EnvironmentDestructionController nunca as remove.
func _criar_barreiras_invisiveis() -> void:
	if has_node("BarreirasInvisiveis"):
		return
	var corpo := StaticBody2D.new()
	corpo.name = "BarreirasInvisiveis"
	corpo.collision_layer = 1   # mesma camada dos tiles; os mandinhos ja colidem com ela
	corpo.collision_mask = 0
	corpo.add_to_group(GRUPO_BARREIRA)
	corpo.set_meta("indestrutivel", true)
	add_child(corpo)

	var e := ESPESSURA_BARREIRA
	var l := limites
	# [centro, tamanho] das paredes: esquerda, direita, cima, baixo (as de cima e baixo
	# cobrem os cantos). Ficam coladas por fora do retangulo da arena.
	var paredes: Array = [
		[Vector2(l.position.x - e * 0.5, l.get_center().y), Vector2(e, l.size.y + e * 2.0)],
		[Vector2(l.end.x + e * 0.5, l.get_center().y), Vector2(e, l.size.y + e * 2.0)],
		[Vector2(l.get_center().x, l.position.y - e * 0.5), Vector2(l.size.x + e * 2.0, e)],
		[Vector2(l.get_center().x, l.end.y + e * 0.5), Vector2(l.size.x + e * 2.0, e)],
	]
	for dados in paredes:
		var forma := RectangleShape2D.new()
		forma.size = dados[1]
		var colisao := CollisionShape2D.new()
		colisao.shape = forma
		colisao.position = dados[0]
		corpo.add_child(colisao)
