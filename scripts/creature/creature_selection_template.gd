extends CharacterBody2D
class_name CreatureSelectionTemplate

signal stats_hovered(creature: CreatureResource)
signal stats_hover_exited(creature: CreatureResource)

@onready var sprite: AnimatedSprite2D = $CreatureSelectionTemplateAnimatedSprite2D
@onready var spotlight: PointLight2D = $PointLight2D
@onready var area_interacao: Area2D = $CreatureSelectionTemplateArea2D

var velocidade := 15.0
var direcao := Vector2.ZERO
var trocar_direcao_timer := 0.0
var pode_andar := true
var centro_circulo := Vector2(320, 180)
var raio_circulo := 150.0 
var escala_base := 2.5	
var tempo_animacao := 0.0 
var intensidade_squash := 0.15 
var velocidade_squash := 8.0
var creature_dados: CreatureResource

func definir_selecao_ativa(ativa: bool) -> void:
	area_interacao.input_pickable = ativa
	if not ativa:
		pode_andar = true
		spotlight.enabled = false
		sprite.frame = 0

func _carregar_creature_data(dados: CreatureResource) -> void:
	creature_dados = dados
	sprite.sprite_frames = dados.creature_sprite_sheet
	print("Criatura carregada: ", creature_dados.creature_name)


func _ready() -> void:
	_sortear_nova_direcao()

func _on_creature_template_area_2d_mouse_entered() -> void:
	sprite.frame = 1
	pode_andar = false
	spotlight.enabled = true
	if creature_dados != null:
		stats_hovered.emit(creature_dados)
	


func _on_creature_template_area_2d_mouse_exited() -> void:
	sprite.frame = 0
	pode_andar = true
	spotlight.enabled = false
	if creature_dados != null:
		stats_hover_exited.emit(creature_dados)

func _physics_process(delta: float) -> void:
	if not pode_andar:
		scale = Vector2.ONE * escala_base 
		return

	velocity = direcao * velocidade

	if direcao.x < 0:
		sprite.flip_h = true
	elif direcao.x > 0:
		sprite.flip_h = false

	tempo_animacao += delta * velocidade_squash
	var onda = sin(tempo_animacao)
	scale.x = escala_base * (1.0 + onda * intensidade_squash)
	scale.y = escala_base * (1.0 - onda * intensidade_squash)


	var distancia = position.distance_to(centro_circulo)
	if distancia > raio_circulo:
		direcao = (centro_circulo - position).normalized()

	trocar_direcao_timer -= delta
	if trocar_direcao_timer <= 0:
		_sortear_nova_direcao()

	move_and_slide()

func _sortear_nova_direcao() -> void:
	var angulo := randf_range(0, TAU)
	direcao = Vector2(cos(angulo), sin(angulo))
	trocar_direcao_timer = randf_range(2, 5)

func _on_creature_selection_template_area_2d_input_event(viewport: Node, event: InputEvent, shape_idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		GameState.definir_mandinho_inicial(creature_dados.duplicate(true))
		if GameState.treinamento:
			GameState.campanha_ativa = false
			get_tree().change_scene_to_file("res://scenes/battle.tscn")
		else:
			GameState.iniciar_campanha()
			get_tree().change_scene_to_file("res://scenes/training.tscn")
