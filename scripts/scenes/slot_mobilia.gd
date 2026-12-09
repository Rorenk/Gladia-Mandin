@tool
class_name SlotMobilia
extends Node2D

@export var id_slot: String = ""
@export var tamanho: Vector2 = Vector2(133, 75):
	set(v):
		tamanho = v
		queue_redraw()
@export var espessura_borda: float = 1.0:
	set(v):
		espessura_borda = v
		queue_redraw()
@export var categorias_aceitas: Array[StringName] = []
@export var sempre_visivel: bool = false
@export_enum("Nenhuma", "Trabalhar") var atividade_especial: String = "Nenhuma"

var _guia: bool = false
var _indicador_interacao: bool = false
var _estado_treinamento: int = 0
var mobilia: mobiliaRS = null
var _sprite: Sprite2D
var _destaque: int = 0

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	add_to_group("slots_mobilia")
	for outro in get_tree().get_nodes_in_group("slots_mobilia"):
		if outro != self and outro is SlotMobilia and outro.chave() == chave():
			push_warning("Slots com a mesma chave '%s': %s e %s" % [chave(), outro.name, name])
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_sprite)
	var salva = GameState.mobilias_colocadas.get(chave())
	if salva != null:
		mobilia = salva
		_mostrar(salva)

func chave() -> String:
	return id_slot if id_slot != "" else String(name)

func _esp() -> float:
	var v: Variant = espessura_borda
	return v if v is float else 1.0

func _area_global() -> Rect2:
	return Rect2(global_position + Vector2(-tamanho.x / 2.0, 0), tamanho)

func contem_ponto(p: Vector2) -> bool:
	return _area_global().has_point(p)

func aceita(m: mobiliaRS) -> bool:
	if mobilia != null or atividade_especial != "Nenhuma":
		return false
	return categorias_aceitas.is_empty() or categorias_aceitas.has(m.categoria)

func colocar(m: mobiliaRS) -> bool:
	if not aceita(m):
		return false
	GameState.inventario.erase(m)
	GameState.mobilias_colocadas[chave()] = m
	GameState.salvar_estado()
	mobilia = m
	_mostrar(m)
	queue_redraw()
	return true

func remover() -> void:
	if mobilia == null:
		return
	GameState.inventario.append(mobilia)
	GameState.mobilias_colocadas.erase(chave())
	GameState.salvar_estado()
	mobilia = null
	_sprite.texture = null
	queue_redraw()

func iniciar_arrasto_da_casa() -> void:
	if mobilia != null and _sprite != null:
		_sprite.modulate.a = 0.35

func mover_arrasto_da_casa(ponto_global: Vector2) -> void:
	if mobilia != null and _sprite != null:
		_sprite.global_position = ponto_global

func cancelar_arrasto_da_casa() -> void:
	if mobilia != null:
		_sprite.modulate.a = 1.0
		_mostrar(mobilia)

func mostrar_indicador_interacao(v: bool) -> void:
	if _indicador_interacao == v:
		return
	_indicador_interacao = v
	queue_redraw()

## 0 sem atividade, 1 disponivel, 2 criatura treinando, 3 aguardando processamento do dia.
func mostrar_estado_treinamento(estado: int) -> void:
	var novo_estado := clampi(estado, 0, 3)
	if _estado_treinamento == novo_estado:
		return
	_estado_treinamento = novo_estado
	queue_redraw()

func _mostrar(m: mobiliaRS) -> void:
	_sprite.texture = m.textura
	if m.textura == null:
		return
	_sprite.scale = m.escala
	var altura := m.textura.get_height() * m.escala.y
	_sprite.position = Vector2(0, tamanho.y - altura / 2.0)

func destacar(m: mobiliaRS) -> void:
	_destaque = 1 if aceita(m) else 2
	queue_redraw()

func limpar_destaque() -> void:
	_destaque = 0
	queue_redraw()

func _draw() -> void:
	var r := Rect2(Vector2(-tamanho.x / 2.0, 0), tamanho)
	if Engine.is_editor_hint():
		draw_rect(r, Color(1, 1, 0, 0.15), true)
		draw_rect(r, Color(1, 1, 0, 0.9), false, _esp())
		return
	if _destaque != 0:
		var cor := Color("#bff266") if _destaque == 1 else Color("#fd355c")
		draw_rect(r, Color(cor, 0.16), true)
		draw_rect(r, Color(cor, 0.72), false, _esp())
	elif _guia or sempre_visivel:
		var neutra := Color("#fddfb6")
		draw_rect(r, Color(neutra, 0.08), true)
		draw_rect(r, Color(neutra, 0.45), false, _esp())
	if _estado_treinamento == 1:
		# Um brilho pequeno e unico marca os espacos que aceitam treino hoje.
		var centro_estado := Vector2(tamanho.x * 0.5 - 8.0, 8.0)
		var cor_estado := Color("#ffc944")
		draw_colored_polygon(PackedVector2Array([
			centro_estado + Vector2(0.0, -3.5),
			centro_estado + Vector2(2.0, -0.8),
			centro_estado + Vector2(3.5, 0.0),
			centro_estado + Vector2(2.0, 0.8),
			centro_estado + Vector2(0.0, 3.5),
			centro_estado + Vector2(-2.0, 0.8),
			centro_estado + Vector2(-3.5, 0.0),
			centro_estado + Vector2(-2.0, -0.8),
		]), Color(cor_estado, 0.78))
		draw_line(centro_estado + Vector2(-5.5, 0.0), centro_estado + Vector2(-4.0, 0.0), Color(cor_estado, 0.55), 1.0, true)
		draw_line(centro_estado + Vector2(4.0, 0.0), centro_estado + Vector2(5.5, 0.0), Color(cor_estado, 0.55), 1.0, true)
	elif _indicador_interacao:
		var centro := Vector2(0, tamanho.y * 0.5)
		var verde := Color("#71e88b")
		draw_circle(centro, 7.0, Color(verde, 0.22))
		draw_arc(centro, 6.0, 0.0, TAU, 24, Color(verde, 0.72), 1.25, true)

func mostrar_guia(v: bool) -> void:
	_guia = v

func atributo_treino() -> String:
	if atividade_especial == "Trabalhar":
		return "Trabalhar"
	if mobilia == null:
		return ""
	return ", ".join(PackedStringArray(mobilia.obter_atributos_treino()))

func atributos_treino() -> Array[String]:
	if mobilia == null:
		return []
	return mobilia.obter_atributos_treino()

func atividade_descricao() -> String:
	var atividade := atributo_treino()
	if atividade.is_empty():
		return ""
	if atividade == "Trabalhar":
		return "Trabalhar"
	return "Treinar " + atividade.to_lower()
