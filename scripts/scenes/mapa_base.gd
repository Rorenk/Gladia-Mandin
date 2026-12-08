class_name MapaBase
extends Node2D

const GRUPO_BARREIRA := "barreira_inquebravel"
const ESPESSURA_BARREIRA := 96.0

@export var limites: Rect2 = Rect2(0, 0, 640, 368)

@onready var spawn_player: Marker2D = $SpawnPlayer
@onready var spawn_cpu: Marker2D = $SpawnCpu
@onready var spawn_player_dois: Marker2D = $SpawnPlayerDois
@onready var spawn_cpu_dois: Marker2D = $SpawnCpuDois

const TEXTURA_MAR := "res://assets/sprites/tilesets/background_ocean.png"
const SHADER_ONDA: Shader = preload("res://scripts/scenes/beach_water_wave.gdshader")
const CENA_PARTICULAS_AREIA: Script = preload("res://scripts/scenes/sand_wind_particles.gd")
const LINHA_ATLAS_AGUA_INICIO := 6
const LINHA_ATLAS_AGUA_FIM := 8

@export_range(0.0, 5.0, 0.1) var deslocamento_mar_em_blocos: float = 2.5
@export_range(1.0, 20.0, 0.5) var periodo_movimento_mar: float = 5.0
@export_range(0.0, 8.0, 0.1) var ondulacao_mar_pixels: float = 1.5
@export_range(0, 80, 1) var quantidade_areia_soprada: int = 18
@export_range(1.0, 50.0, 1.0) var velocidade_areia_soprada: float = 14.0

var _camadas_de_mar: Array[TileMapLayer] = []
var _posicoes_iniciais_mar: Array[Vector2] = []
var _amplitudes_horizontais: Array[float] = []
var _fases_horizontais: Array[float] = []
var _velocidades_horizontais: Array[float] = []
var _tempo_onda_mar: float = 0.0
var _rng_mar := RandomNumberGenerator.new()

func _ready() -> void:
	_criar_barreiras_invisiveis()
	_rng_mar.randomize()
	_criar_areia_soprada()
	for node in find_children("*", "TileMapLayer", true, false):
		var camada := node as TileMapLayer
		if not _camada_usa_textura_do_mar(camada):
			continue
		var faixas_de_onda := _separar_tiles_de_agua(camada)
		for faixa_onda in faixas_de_onda:
			_camadas_de_mar.append(faixa_onda)
			_posicoes_iniciais_mar.append(faixa_onda.position)
			_amplitudes_horizontais.append(_rng_mar.randf_range(1.0, 5.0))
			_fases_horizontais.append(_rng_mar.randf_range(0.0, TAU))
			_velocidades_horizontais.append(_rng_mar.randf_range(0.75, 1.5))
			var material_onda := ShaderMaterial.new()
			material_onda.shader = SHADER_ONDA
			material_onda.set_shader_parameter("wave_amplitude", ondulacao_mar_pixels)
			faixa_onda.material = material_onda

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

func _criar_areia_soprada() -> void:
	if quantidade_areia_soprada <= 0 or limites.size.x <= 0.0 or limites.size.y <= 0.0:
		return
	var particulas := Node2D.new()
	particulas.name = "AreiaSoprada"
	particulas.set_script(CENA_PARTICULAS_AREIA)
	particulas.set("area_size", limites.size)
	particulas.set("quantidade", quantidade_areia_soprada)
	particulas.set("velocidade", velocidade_areia_soprada)
	particulas.position = limites.position
	particulas.z_index = 1
	add_child(particulas)

func _process(delta: float) -> void:
	if _camadas_de_mar.is_empty():
		return
	_tempo_onda_mar += delta
	var duracao := maxf(periodo_movimento_mar, 0.1)
	var fase_global := TAU * _tempo_onda_mar / duracao
	for indice in range(_camadas_de_mar.size()):
		var camada := _camadas_de_mar[indice]
		if not is_instance_valid(camada) or camada.tile_set == null:
			continue
		var altura_tile := float(camada.tile_set.tile_size.y)
		var deslocamento_vertical := altura_tile * deslocamento_mar_em_blocos * (1.0 - cos(fase_global)) * 0.5
		var fase_horizontal := _tempo_onda_mar * _velocidades_horizontais[indice] + _fases_horizontais[indice]
		var deslocamento_horizontal := sin(fase_horizontal) * _amplitudes_horizontais[indice]
		camada.position = _posicoes_iniciais_mar[indice] + Vector2(deslocamento_horizontal, deslocamento_vertical)

func _camada_usa_textura_do_mar(camada: TileMapLayer) -> bool:
	if camada == null or camada.tile_set == null:
		return false
	for indice in range(camada.tile_set.get_source_count()):
		var source_id := camada.tile_set.get_source_id(indice)
		var atlas := camada.tile_set.get_source(source_id) as TileSetAtlasSource
		if atlas != null and atlas.texture != null and atlas.texture.resource_path == TEXTURA_MAR:
			return true
	return false

func _separar_tiles_de_agua(camada: TileMapLayer) -> Array[TileMapLayer]:
	var faixas_de_onda: Array[TileMapLayer] = []
	var celulas: Array[Vector2i] = camada.get_used_cells()
	if celulas.is_empty():
		return faixas_de_onda

	var celulas_por_linha: Dictionary = {}
	for celula in celulas:
		var source_id := camada.get_cell_source_id(celula)
		var source := camada.tile_set.get_source(source_id) as TileSetAtlasSource
		if source == null or source.texture == null or source.texture.resource_path != TEXTURA_MAR:
			continue
		var atlas_coords := camada.get_cell_atlas_coords(celula)
		if atlas_coords.y >= LINHA_ATLAS_AGUA_INICIO and atlas_coords.y <= LINHA_ATLAS_AGUA_FIM:
			if not celulas_por_linha.has(atlas_coords.y):
				celulas_por_linha[atlas_coords.y] = []
			celulas_por_linha[atlas_coords.y].append(celula)

	for linha in range(LINHA_ATLAS_AGUA_INICIO, LINHA_ATLAS_AGUA_FIM + 1):
		if not celulas_por_linha.has(linha):
			continue
		var faixa_onda := TileMapLayer.new()
		faixa_onda.name = "FaixaOndaMovel%d" % linha
		faixa_onda.tile_set = camada.tile_set
		faixa_onda.position = camada.position
		faixa_onda.rotation = camada.rotation
		faixa_onda.scale = camada.scale
		faixa_onda.z_index = camada.z_index + 1
		faixa_onda.texture_filter = camada.texture_filter
		camada.add_sibling(faixa_onda)
		for celula: Vector2i in celulas_por_linha[linha]:
			faixa_onda.set_cell(celula, camada.get_cell_source_id(celula), camada.get_cell_atlas_coords(celula), camada.get_cell_alternative_tile(celula))
			camada.erase_cell(celula)
		faixa_onda.update_internals()
		faixas_de_onda.append(faixa_onda)
	camada.update_internals()
	return faixas_de_onda
