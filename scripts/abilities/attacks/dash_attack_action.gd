extends Node

const ATTACK_EFFECTS := preload("res://scripts/abilities/attacks/attack_effects.gd")

var attack: DashAttackBase
var caster: CreatureBattleTemplate
var target: CreatureBattleTemplate
var direction := Vector2.ZERO
var _hit_targets: Array[CreatureBattleTemplate] = []
var _hit_environment: Dictionary = {}
var _original_mask := 0

func configure(data: DashAttackBase, user: CreatureBattleTemplate, enemy: CreatureBattleTemplate, dash_direction: Vector2) -> void:
	attack = data
	caster = user
	target = enemy
	direction = dash_direction
	_run()

func _run() -> void:
	if attack.charge_time > 0.0:
		await get_tree().create_timer(attack.charge_time).timeout
	if not is_instance_valid(caster) or not _target_is_alive():
		queue_free()
		return
	direction = (target.global_position - caster.global_position).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	if caster.movimento_bloqueado:
		_check_targets()
		ATTACK_EFFECTS.spawn(attack.attack_particle, caster.get_parent(), caster.global_position, direction.angle())
		queue_free()
		return
	await get_tree().physics_frame
	if not is_instance_valid(caster):
		queue_free()
		return
	caster.dash_attack_active = true
	_original_mask = caster.collision_mask
	if attack is PiercingChargeAttack:
		caster.collision_mask &= ~caster.inimigos_mask
	var elapsed := 0.0
	while elapsed < attack.dash_duration and is_instance_valid(caster) and _target_is_alive():
		var delta := 1.0 / float(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60))
		caster.velocity = direction * attack.dash_speed
		caster.move_and_slide()
		_corrigir_posicao_fora_da_arena()
		_check_targets()
		elapsed += delta
		if not attack is PiercingChargeAttack and not _hit_targets.is_empty():
			break
		await get_tree().physics_frame
	if is_instance_valid(caster):
		caster.velocity = Vector2.ZERO
		caster.collision_mask = _original_mask
		caster.dash_attack_active = false
	queue_free()

func _corrigir_posicao_fora_da_arena() -> void:
	if not is_instance_valid(caster):
		return
	var batalha := caster.get_parent()
	if batalha == null:
		return
	for node in batalha.get_children():
		var mapa := node as MapaBase
		if mapa == null:
			continue
		var limites: Rect2 = mapa.global_transform * mapa.limites
		var margem := 0.0
		var colisao := caster.get_node_or_null("CreatureHitboxCollisionShape2D") as CollisionShape2D
		if colisao != null and colisao.shape is CircleShape2D:
			var escala := maxf(absf(caster.global_scale.x), absf(caster.global_scale.y))
			margem = (colisao.shape as CircleShape2D).radius * escala
		var limite_minimo := limites.position + Vector2.ONE * margem
		var limite_maximo := limites.end - Vector2.ONE * margem
		var posicao := caster.global_position
		if posicao.x < limite_minimo.x or posicao.x > limite_maximo.x or posicao.y < limite_minimo.y or posicao.y > limite_maximo.y:
			caster.global_position = posicao.clamp(limite_minimo, limite_maximo)

func _target_is_alive() -> bool:
	return is_instance_valid(target) and target.creature_dados != null and target.creature_dados.creature_current_hp > 0

func _check_targets() -> void:
	if not is_instance_valid(caster):
		return
	for index in caster.get_slide_collision_count():
		var collision := caster.get_slide_collision(index)
		var collider: Object = collision.get_collider()
		var collided_creature := collider as CreatureBattleTemplate
		if collided_creature != null and _process_target(collided_creature):
			return
		if collided_creature == null:
			_process_environment(collider, collision.get_collider_rid(), collision.get_position())

	var query := PhysicsShapeQueryParameters2D.new()
	var collision := caster.get_node("CreatureHitboxCollisionShape2D") as CollisionShape2D
	query.shape = collision.shape
	query.transform = Transform2D(0.0, caster.global_position)
	query.collision_mask = caster.inimigos_mask
	query.collide_with_bodies = true
	query.collide_with_areas = false
	for result in caster.get_world_2d().direct_space_state.intersect_shape(query, 16):
		var body := result.collider as CreatureBattleTemplate
		if body != null and _process_target(body):
			break

func _process_environment(collider: Object, collider_rid: RID, hit_position: Vector2) -> void:
	if collider == null:
		return
	var key := str(collider_rid)
	if _hit_environment.has(key):
		return
	var controller := get_tree().get_first_node_in_group("environment_destruction_controllers")
	if controller == null:
		return
	var amount := maxi(attack.calcular_dano(caster, attack.damage), 1)
	if bool(controller.call("apply_impact", collider, collider_rid, amount, hit_position)):
		_hit_environment[key] = true

func _process_target(body: CreatureBattleTemplate) -> bool:
	if body.creature_dados == null or body.creature_dados.creature_current_hp <= 0 or body in _hit_targets:
		return false
	_hit_targets.append(body)
	var base_knockback := attack.knockback_force if attack.has_knockback else 0.0
	var impacto := attack.calcular_impacto(caster, attack.damage, base_knockback, attack.knockback_duration)
	caster.aplicar_dano_de_ataque(body, attack, impacto["damage"], impacto["critical"])
	if impacto["knockback_force"] > 0.0 and body.creature_dados.creature_current_hp > 0:
		body.apply_knockback(direction * impacto["knockback_force"], impacto["knockback_duration"], impacto["damage"])
	ATTACK_EFFECTS.spawn(attack.attack_particle, caster.get_parent(), body.global_position, direction.angle())
	var stop := attack is not PiercingChargeAttack or _hit_targets.size() > (attack as PiercingChargeAttack).extra_targets
	if stop:
		caster.velocity = Vector2.ZERO
	return stop
