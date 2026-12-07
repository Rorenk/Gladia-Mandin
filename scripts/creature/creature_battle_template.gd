extends CharacterBody2D
class_name CreatureBattleTemplate

signal creature_defeated(criatura: CreatureBattleTemplate)
signal stats_hovered(criatura: CreatureBattleTemplate)
signal stats_hover_exited(criatura: CreatureBattleTemplate)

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
const INTERVALO_REACAO_TREINAMENTO := 0.28


var estado_anim: EstadoAnim = EstadoAnim.IDLE
var _anim_derrotado := false
var _anim_vitorioso := false
var _anim_dano_timer := 0.0
var _anim_ataque_timer := 0.0
var _anim_vitoria_tempo := 0.0
var _reacao_treinamento: String = ""
var _reacao_treinamento_timer := 0.0
var _reacao_treinamento_tempo := 0.0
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
var _last_move_position := Vector2.ZERO
var _stuck_timer := 0.0
var _detour_timer := 0.0
var _detour_target := Vector2.ZERO


# ===================== EFEITOS DE ITEM =====================
# Efeitos do item equipado. São cópias: o estado de cada efeito (ex.: "primeiro
# golpe já usado") vale só para esta criatura nesta batalha.
var efeitos: Array[ItemEffect] = []

func definir_efeitos(lista: Array[ItemEffect]) -> void:
	efeitos.clear()
	for efeito in lista:
		if efeito != null:
			efeitos.append(efeito.duplicate() as ItemEffect)

func cooldown_com_efeitos(base: float) -> float:
	base *= 1.0 - clampf(creature_dados.reducao_cooldown_mobilias, 0.0, 0.75)
	for efeito in efeitos:
		base = efeito.modificar_cooldown(base)
	return base

func aplicar_efeitos_antes_do_hit(ctx: HitContext) -> void:
	for efeito in efeitos:
		efeito.modificar_dano_causado(ctx)

func aplicar_efeitos_apos_o_hit(ctx: HitContext, dano_aplicado: int) -> void:
	for efeito in efeitos:
		efeito.ao_causar_dano(ctx, dano_aplicado)
# ===========================================================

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
	_last_move_position = global_position
	nav_agent.path_desired_distance = 8.0
	nav_agent.target_desired_distance = 18.0
	_sortear_nova_direcao()

func _on_creature_battle_template_area_2d_mouse_entered() -> void:
	pode_andar = false
	stats_hovered.emit(self)


func _on_creature_battle_template_area_2d_mouse_exited() -> void:
	pode_andar = true
	stats_hover_exited.emit(self)


func apply_knockback(force: Vector2, duration: float, attack_damage: int = 0) -> void:
	force *= knockback_mult
	duration *= knockback_mult
	is_in_knockback = true
	var vel = force
	var tempo_restante = duration
	var impacted_environment: Dictionary = {}

	while tempo_restante > 0.0:
		# physics_frame continua sendo emitido no pause: espera sem mover.
		if not can_process():
			await get_tree().physics_frame
			continue
		var delta = get_process_delta_time()
		velocity = vel
		move_and_slide()
		for collision_index in get_slide_collision_count():
			var collision := get_slide_collision(collision_index)
			var obstacle: Object = collision.get_collider()
			if obstacle == null:
				continue
			var obstacle_id := obstacle.get_instance_id()
			if impacted_environment.has(obstacle_id):
				continue
			for controller in get_tree().get_nodes_in_group("environment_destruction_controllers"):
				if bool(controller.call("apply_impact", obstacle, collision.get_collider_rid(), maxi(attack_damage, 1))):
					impacted_environment[obstacle_id] = true
					var collision_damage := maxi(roundi(float(attack_damage) * 0.25), 0)
					if collision_damage > 0:
						creature_dados.receber_dano(collision_damage)
					break
		if creature_dados.creature_current_hp <= 0:
			break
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

	attack_manager.use_basic_attack(creature_dados.basic_attack, self, alvo)
	# Durante o cooldown, mantenha a posição de combate quando já estiver no alcance.
	var fugindo: bool = attack_manager.todos_em_cooldown()
	if fugindo:
		_detour_timer = maxf(0.0, _detour_timer - delta)
		if _detour_timer > 0.0:
			nav_agent.target_position = _detour_target
		else:
			nav_agent.target_position = _ponto_de_fuga(delta, not _fugindo_antes)
	else:
		_detour_timer = maxf(0.0, _detour_timer - delta)
		if _detour_timer > 0.0:
			nav_agent.target_position = _detour_target
		else:
			nav_agent.target_position = alvo.global_position
	_fugindo_antes = fugindo

	if nav_agent.is_navigation_finished():
		velocity = Vector2.ZERO
		return

	var proximo_ponto := nav_agent.get_next_path_position()
	var direcao_nav = (proximo_ponto - global_position).normalized()
	var velocidade := creature_dados.creature_speed * (multiplicador_fuga if fugindo else 1.0)
	velocity = direcao_nav * velocidade

	if direcao_nav.x < 0:
		sprite.flip_h = true
	elif direcao_nav.x > 0:
		sprite.flip_h = false

	move_and_slide()
	var deslocamento := global_position.distance_to(_last_move_position)
	if velocity.length() > 15.0 and deslocamento < 0.6:
		_stuck_timer += delta
	else:
		_stuck_timer = 0.0
	_last_move_position = global_position
	if _stuck_timer >= 0.45:
		_criar_desvio()
		_stuck_timer = 0.0

func _criar_desvio() -> void:
	if not is_instance_valid(alvo):
		return
	var toward := (alvo.global_position - global_position).normalized()
	var fugindo: bool = attack_manager.todos_em_cooldown()
	if fugindo:
		toward = -toward
	if toward == Vector2.ZERO:
		return
	var nav_map := nav_agent.get_navigation_map()
	var best := global_position
	var best_score := INF
	for degrees in [-75.0, 75.0, -120.0, 120.0]:
		var candidate := global_position + toward.rotated(deg_to_rad(degrees)) * 64.0
		candidate = NavigationServer2D.map_get_closest_point(nav_map, candidate)
		var score := global_position.distance_to(candidate)
		if fugindo:
			score -= candidate.distance_to(alvo.global_position) * 0.35
		else:
			score += candidate.distance_to(alvo.global_position) * 0.35
		if candidate.distance_to(global_position) > 12.0 and score < best_score:
			best = candidate
			best_score = score
	if best != global_position:
		_detour_target = best
		_detour_timer = 0.9

func _ponto_de_fuga(delta: float, comecou: bool) -> Vector2:
	_fuga_timer -= delta
	if comecou or _fuga_timer <= 0.0 or global_position.distance_to(_fuga_destino) < 20.0:
		_fuga_destino = _escolher_destino_fuga()
		_fuga_timer = randf_range(fuga_troca_min, fuga_troca_max)
	return _fuga_destino


func _escolher_destino_fuga() -> Vector2:
	if not is_instance_valid(alvo):
		return global_position
	var away := (global_position - alvo.global_position).normalized()
	if away == Vector2.ZERO:
		away = Vector2.RIGHT.rotated(randf() * TAU)
	var nav_map := nav_agent.get_navigation_map()
	var melhor := global_position
	var melhor_nota := -INF
	var area_query := PhysicsShapeQueryParameters2D.new()
	var area_shape := CircleShape2D.new()
	area_shape.radius = 26.0
	area_query.shape = area_shape
	area_query.collision_mask = 1
	area_query.collide_with_bodies = true
	area_query.collide_with_areas = false

	# sorteia alguns candidatos e fica com o que dá mais distância do inimigo
	for degrees in [-80.0, -55.0, -30.0, 0.0, 30.0, 55.0, 80.0, 140.0, -140.0]:
		var direction := away.rotated(deg_to_rad(degrees))
		var distance := randf_range(distancia_fuga * 0.65, distancia_fuga)
		var candidate := NavigationServer2D.map_get_closest_point(nav_map, global_position + direction * distance)
		if candidate.distance_to(global_position) < 28.0:
			continue
		var path := NavigationServer2D.map_get_path(nav_map, global_position, candidate, true)
		if path.size() < 2:
			continue
		var path_length := 0.0
		for point_index in range(1, path.size()):
			path_length += path[point_index - 1].distance_to(path[point_index])
		area_query.transform = Transform2D(0.0, candidate)
		var blockers := get_world_2d().direct_space_state.intersect_shape(area_query, 8)
		var open_bonus := 1.0 / (1.0 + float(blockers.size()))
		var away_score := (candidate - global_position).normalized().dot(away)
		var score := candidate.distance_to(alvo.global_position) + open_bonus * 70.0 + away_score * 45.0 - absf(path_length - distance) * 0.25
		if score > melhor_nota:
			melhor_nota = score
			melhor = candidate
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

func animar_reacao_treinamento(resultado: String, duracao: float = 1.5) -> void:
	_reacao_treinamento = resultado
	_reacao_treinamento_timer = maxf(duracao, 0.0)
	_reacao_treinamento_tempo = 0.0
	_anim_ataque_timer = 0.0
	_anim_dano_timer = 0.0
	if sprite != null:
		sprite.frame = FRAME_IDLE

func _anim_on_hp_changed() -> void:
	var hp := creature_dados.creature_current_hp
	if hp < _hp_anterior:   # só dano; cura não dispara a animação
		_anim_dano_timer = TEMPO_POS_DANO
	_hp_anterior = hp

func _atualizar_animacao(delta: float) -> void:
	if _reacao_treinamento_timer > 0.0:
		_reacao_treinamento_timer = maxf(0.0, _reacao_treinamento_timer - delta)
		_reacao_treinamento_tempo += delta
		if _reacao_treinamento_timer <= 0.0:
			_reacao_treinamento = ""
			sprite.frame = FRAME_IDLE
			return
		var frame_reacao := FRAME_IDLE
		var fase_reacao := int(_reacao_treinamento_tempo / INTERVALO_REACAO_TREINAMENTO) % 2 == 1
		if fase_reacao and _reacao_treinamento == "excelente":
			frame_reacao = FRAME_HAPPY
		elif fase_reacao and _reacao_treinamento == "ruim":
			frame_reacao = FRAME_DEFEAT
		sprite.frame = frame_reacao
		return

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
