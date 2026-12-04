extends CharacterBody2D
class_name CreatureBattleTemplate

signal creature_defeated(criatura: CreatureBattleTemplate)

const DAMAGE_NUMBER_SCENE: PackedScene = preload("res://scenes/damage_number.tscn")


@onready var sprite: AnimatedSprite2D = $CreatureBattleTemplateAnimatedSprite2D
@onready var nav_agent: NavigationAgent2D = $CreatureNavigationAgent2D
@onready var life_bar: ProgressBar = $CreatureProgressBar
@onready var attack_manager: Node = $CreatureAttackManager

@export var hop_altura := 6.0
@export var hop_distancia := 40.0
@export var hop_squash := 0.08
@export var hop_velocidade := 2.0

@export var distancia_fuga := 200.0
@export var multiplicador_fuga := 1.2

@export var knockback_mult := 0.4
@export var fuga_desvio_max := 80.0   # graus de desvio para cada lado
@export var fuga_troca_min := 0.6     # tempo mínimo até escolher outro destino
@export var fuga_troca_max := 1.4


# ---- animação por estados ----
enum EstadoAnim { IDLE, VICTORY, ATTACK, DAMAGE, DEFEAT }

# Ordem dos frames no sprite sheet (ajuste aqui se a sua for diferente)
const FRAME_IDLE := 0
const FRAME_HAPPY := 1
const FRAME_DAMAGE := 2
const FRAME_DEFEAT := 3
const FRAME_ATTACK := 4

const TEMPO_POS_DANO := 0.7
const TEMPO_POS_ATAQUE := 0.5
const INTERVALO_VITORIA := 0.6


var estado_anim: EstadoAnim = EstadoAnim.IDLE
var _anim_derrotado := false
var _anim_vitorioso := false
var _anim_dano_timer := 0.0
var _anim_ataque_timer := 0.0
var _anim_vitoria_tempo := 0.0
var _hp_anterior := 0
# --------------------------------

var _fuga_timer := 0.0
var _fuga_destino := Vector2.ZERO
var _fugindo_antes := false

var direcao := Vector2.ZERO
var trocar_direcao_timer := 0.0
var escala_base := 0.7
var pode_andar := true
var creature_dados: CreatureResource
var alvo: CreatureBattleTemplate
var is_in_knockback := false
var dash_attack_active := false
var inimigos_mask := 0
var _hop_fase := 0.0
var _sprite_pos_base := Vector2.ZERO
var _sprite_scale_base := Vector2.ONE


func _carregar_creature_data(dados: CreatureResource) -> void:
	creature_dados = dados
	creature_dados.inicializar()
	creature_dados.hp_changed.connect(update_life_bar)
	creature_dados.hp_changed.connect(_anim_on_hp_changed)
	creature_dados.defeated.connect(_on_defeated)
	if not creature_dados.damage_received.is_connected(_on_damage_received):
		creature_dados.damage_received.connect(_on_damage_received)
	attack_manager.inicializar(creature_dados.basic_attack)
	sprite.sprite_frames = dados.creature_sprite_sheet
	sprite.stop()
	_hp_anterior = creature_dados.creature_current_hp
	print("Criatura carregada: ", creature_dados.creature_name)
	update_life_bar()

func _on_damage_received(amount: int) -> void:
	if amount <= 0 or not is_inside_tree():
		return
	var damage_number := DAMAGE_NUMBER_SCENE.instantiate() as DamageNumber
	get_parent().add_child(damage_number)
	damage_number.global_position = global_position + Vector2(randf_range(-8.0, 8.0), -14.0)
	damage_number.configure(amount)


func update_life_bar() -> void:
		life_bar.max_value = creature_dados.creature_max_hp
		life_bar.value = creature_dados.creature_current_hp

func _on_defeated() -> void:
	_anim_derrotado = true
	alvo = null
	creature_defeated.emit(self)

func _ready() -> void:
	_sprite_pos_base = sprite.position
	_sprite_scale_base = sprite.scale
	_sortear_nova_direcao()

func _on_creature_battle_template_area_2d_mouse_entered() -> void:
	pode_andar = false


func _on_creature_battle_template_area_2d_mouse_exited() -> void:
	pode_andar = true


func apply_knockback(force: Vector2, duration: float) -> void:
	force *= knockback_mult
	duration *= knockback_mult
	is_in_knockback = true
	var vel = force
	var tempo_restante = duration

	while tempo_restante > 0.0:
		# physics_frame continua sendo emitido no pause: espera sem mover.
		if not can_process():
			await get_tree().physics_frame
			continue
		var delta = get_process_delta_time()
		velocity = vel
		move_and_slide()
		vel = vel.move_toward(Vector2.ZERO, vel.length() / tempo_restante * delta)
		tempo_restante -= delta
		await get_tree().physics_frame

	velocity = Vector2.ZERO
	is_in_knockback = false

func _process(delta: float) -> void:
	_atualizar_pulinho(delta)
	_atualizar_animacao(delta)

func _physics_process(delta: float) -> void:
	if is_in_knockback or dash_attack_active: return
	scale = Vector2.ONE * escala_base
	if alvo == null:
		return

	var fugindo: bool = attack_manager.todos_em_cooldown()

	attack_manager.use_basic_attack(creature_dados.basic_attack, self, alvo)

	if fugindo:
		nav_agent.target_position = _ponto_de_fuga(delta, not _fugindo_antes)
	else:
		nav_agent.target_position = alvo.global_position
	_fugindo_antes = fugindo

	if nav_agent.is_navigation_finished():
		velocity = Vector2.ZERO
		return

	var proximo_ponto := nav_agent.get_next_path_position()
	var direcao_nav = (proximo_ponto - global_position).normalized()
	var mult := multiplicador_fuga if fugindo else 1.0
	velocity = direcao_nav * creature_dados.creature_speed * mult

	if direcao_nav.x < 0:
		sprite.flip_h = true
	elif direcao_nav.x > 0:
		sprite.flip_h = false

	move_and_slide()

func _ponto_de_fuga(delta: float, comecou: bool) -> Vector2:
	_fuga_timer -= delta
	if comecou or _fuga_timer <= 0.0 or global_position.distance_to(_fuga_destino) < 20.0:
		_fuga_destino = _escolher_destino_fuga()
		_fuga_timer = randf_range(fuga_troca_min, fuga_troca_max)
	return _fuga_destino


func _escolher_destino_fuga() -> Vector2:
	var longe := (global_position - alvo.global_position).normalized()
	if longe == Vector2.ZERO:
		longe = Vector2.RIGHT.rotated(randf() * TAU)

	var mapa := nav_agent.get_navigation_map()
	var melhor := global_position
	var melhor_nota := -INF

	# sorteia alguns candidatos e fica com o que dá mais distância do inimigo
	for i in 6:
		var angulo := deg_to_rad(randf_range(-fuga_desvio_max, fuga_desvio_max))
		var dist := randf_range(distancia_fuga * 0.5, distancia_fuga)
		var candidato := global_position + longe.rotated(angulo) * dist
		candidato = NavigationServer2D.map_get_closest_point(mapa, candidato)
		var nota := candidato.distance_to(alvo.global_position) + randf_range(0.0, 60.0)
		if nota > melhor_nota:
			melhor_nota = nota
			melhor = candidato
	return melhor

func _sortear_nova_direcao() -> void:
	var angulo := randf_range(0, TAU)
	direcao = Vector2(cos(angulo), sin(angulo))
	trocar_direcao_timer = randf_range(2, 5)

func definir_time(meu_time: int, times_inimigos: Array) -> void:
	add_to_group("battle_creatures")
	collision_layer = 0
	set_collision_layer_value(meu_time, true)
	collision_mask = 1
	inimigos_mask = 1
	for t in times_inimigos:
		set_collision_mask_value(t, true)
		inimigos_mask |= 1 << (t - 1)
		
func _atualizar_pulinho(delta: float) -> void:
	var vel := 0.0
	if alvo != null and not is_in_knockback:
		vel = velocity.length()

	if vel > 5.0:
		# a fase avança pela distância percorrida, não pelo tempo
		_hop_fase = fmod(_hop_fase + vel * hop_velocidade * delta / hop_distancia, 1.0)
		var hop := sin(_hop_fase * PI)   # 0 → 1 → 0 a cada pulinho
		sprite.position.y = _sprite_pos_base.y - hop * hop_altura
		var s := hop_squash * (hop - 0.5) * 2.0   # estica no ar, achata ao pousar
		sprite.scale = Vector2(_sprite_scale_base.x * (1.0 - s * 0.5), _sprite_scale_base.y * (1.0 + s))
	else:
		# parado: volta suavemente ao repouso
		_hop_fase = 0.0
		var t := 1.0 - exp(-12.0 * delta)
		sprite.position = sprite.position.lerp(_sprite_pos_base, t)
		sprite.scale = sprite.scale.lerp(_sprite_scale_base, t)


# ===================== ANIMAÇÃO POR ESTADOS =====================

# Ganchos chamados de fora (AttackManager e battle.gd)
func anim_ataque() -> void:
	_anim_ataque_timer = TEMPO_POS_ATAQUE

func anim_vitoria() -> void:
	_anim_vitorioso = true
	_anim_vitoria_tempo = 0.0
	_anim_ataque_timer = 0.0

func _anim_on_hp_changed() -> void:
	var hp := creature_dados.creature_current_hp
	if hp < _hp_anterior:   # só dano; cura não dispara a animação
		_anim_dano_timer = TEMPO_POS_DANO
	_hp_anterior = hp

func _atualizar_animacao(delta: float) -> void:
	# Damage: durante o knockback o timer fica cheio; ao acabar, corre 0,5 s
	if is_in_knockback:
		_anim_dano_timer = TEMPO_POS_DANO
	else:
		_anim_dano_timer = maxf(0.0, _anim_dano_timer - delta)

	# Attack: enquanto o Cast durar, o timer não corre
	_anim_ataque_timer = maxf(0.0, _anim_ataque_timer - delta)

	estado_anim = _calcular_estado_anim()
	if estado_anim == EstadoAnim.VICTORY:
		_anim_vitoria_tempo += delta

	var frame := FRAME_IDLE
	match estado_anim:
		EstadoAnim.DEFEAT:
			frame = FRAME_DEFEAT
		EstadoAnim.DAMAGE:
			frame = FRAME_DAMAGE
		EstadoAnim.ATTACK:
			frame = FRAME_ATTACK
		EstadoAnim.VICTORY:
			var par := int(_anim_vitoria_tempo / INTERVALO_VITORIA) % 2 == 0
			frame = FRAME_HAPPY if par else FRAME_IDLE
	if sprite.frame != frame:
		sprite.frame = frame

func _calcular_estado_anim() -> EstadoAnim:
	if _anim_derrotado:
		return EstadoAnim.DEFEAT
	if _anim_dano_timer > 0.0:
		return EstadoAnim.DAMAGE
	if _anim_ataque_timer > 0.0:
		return EstadoAnim.ATTACK
	if _anim_vitorioso:
		return EstadoAnim.VICTORY
	return EstadoAnim.IDLE
