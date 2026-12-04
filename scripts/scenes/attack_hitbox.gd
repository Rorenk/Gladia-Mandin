extends Area2D
class_name AttackHitbox

var damage: int
var already_hit: Array[CreatureBattleTemplate] = []
var knockback_direction := Vector2.ZERO
var knockback_force := 0.0
var knockback_duration := 0.0
var velocity := Vector2.ZERO
var destroy_on_hit := true
var caster: CreatureBattleTemplate
var homing_target: CreatureBattleTemplate
var homing_turn_rate := 0.0
var ricochets_remaining := 0
var ricochet_range := 220.0
var pierced_targets := 0
var _last_hit: CreatureBattleTemplate
var _allow_repeat_hit := false
var _bouncing_away := false
var hit_particle: PackedScene
var attack_texture: Texture2D

func hitbox_config(shape: Shape2D, dano: int, duration: float, texture: Texture2D) -> void:
	$AttackHitboxCollision.shape = shape
	if texture != null:
		$Sprite2D.texture = texture
		if velocity != Vector2.ZERO:
			$Sprite2D.rotation = velocity.angle()
	damage = dano
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	await get_tree().create_timer(maxf(duration, 0.01), false).timeout
	if is_instance_valid(self):
		queue_free()

func _physics_process(delta: float) -> void:
	if _bouncing_away and is_instance_valid(_last_hit):
		if global_position.distance_to(_last_hit.global_position) >= 34.0:
			_bouncing_away = false
			homing_target = _last_hit
			homing_turn_rate = 10000.0
	elif homing_turn_rate > 0.0 and is_instance_valid(homing_target):
		var desired := (homing_target.global_position - global_position).normalized()
		if velocity.length() > 0.0:
			var current := velocity.normalized()
			var angle := current.angle_to(desired)
			var max_turn := deg_to_rad(homing_turn_rate) * delta
			velocity = current.rotated(clampf(angle, -max_turn, max_turn)) * velocity.length()
	global_position += velocity * delta

func _on_body_entered(body: Node2D) -> void:
	if not body is CreatureBattleTemplate or body == caster:
		return
	var criatura := body as CreatureBattleTemplate
	if criatura in already_hit and not _allow_repeat_hit:
		return
	_allow_repeat_hit = false
	if not criatura in already_hit:
		already_hit.append(criatura)
	_last_hit = criatura
	criatura.creature_dados.receber_dano(damage)
	if knockback_force > 0.0 and knockback_direction != Vector2.ZERO:
		criatura.apply_knockback(knockback_direction * knockback_force, knockback_duration)
	_spawn_attack_particle(global_position)

	if ricochets_remaining > 0:
		ricochets_remaining -= 1
		var proximo := _achar_alvo_ricochete()
		if proximo != null:
			if proximo == criatura:
				_bouncing_away = true
				homing_target = null
				velocity = -velocity.normalized() * maxf(velocity.length(), 1.0)
			else:
				homing_target = proximo
				homing_turn_rate = 10000.0
				velocity = (proximo.global_position - global_position).normalized() * maxf(velocity.length(), 1.0)
			_allow_repeat_hit = true
			return
	if pierced_targets > 0:
		pierced_targets -= 1
		return
	if destroy_on_hit:
		queue_free()

func _achar_alvo_ricochete() -> CreatureBattleTemplate:
	var melhor: CreatureBattleTemplate
	var menor_distancia := INF
	var repeticao: CreatureBattleTemplate
	var distancia_repeticao := INF
	for node in get_tree().get_nodes_in_group("battle_creatures"):
		if not node is CreatureBattleTemplate or node == caster:
			continue
		var criatura := node as CreatureBattleTemplate
		if is_instance_valid(caster) and (criatura.collision_layer & caster.inimigos_mask) == 0:
			continue
		var distancia := global_position.distance_squared_to(criatura.global_position)
		if distancia > ricochet_range * ricochet_range:
			continue
		if criatura in already_hit:
			if distancia < distancia_repeticao:
				distancia_repeticao = distancia
				repeticao = criatura
		elif distancia < menor_distancia:
			menor_distancia = distancia
			melhor = criatura
	return melhor if melhor != null else repeticao

func _spawn_attack_particle(posicao: Vector2) -> void:
	if hit_particle == null:
		return
	var efeito := hit_particle.instantiate() as Node2D
	get_parent().add_child(efeito)
	efeito.global_position = posicao
	var particulas: Node = efeito.get_child(0)
	if particulas is GPUParticles2D:
		(particulas as GPUParticles2D).finished.connect(efeito.queue_free)
		(particulas as GPUParticles2D).emitting = true
	elif particulas is CPUParticles2D:
		(particulas as CPUParticles2D).finished.connect(efeito.queue_free)
		(particulas as CPUParticles2D).emitting = true
