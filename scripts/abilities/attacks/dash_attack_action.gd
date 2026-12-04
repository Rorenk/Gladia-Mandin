extends Node

var attack: DashAttackBase
var caster: CreatureBattleTemplate
var direction := Vector2.ZERO
var _hit_targets: Array[CreatureBattleTemplate] = []
var _original_mask := 0

func configure(data: DashAttackBase, user: CreatureBattleTemplate, dash_direction: Vector2) -> void:
	attack = data
	caster = user
	direction = dash_direction
	_run()

func _run() -> void:
	if attack.charge_time > 0.0:
		await get_tree().create_timer(attack.charge_time).timeout
	if not is_instance_valid(caster) or caster.alvo == null:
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
	while elapsed < attack.dash_duration and is_instance_valid(caster) and caster.alvo != null:
		var delta := 1.0 / float(ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60))
		caster.velocity = direction * attack.dash_speed
		caster.move_and_slide()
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

func _check_targets() -> void:
	if not is_instance_valid(caster):
		return
	for index in caster.get_slide_collision_count():
		var collision := caster.get_slide_collision(index)
		var collided_creature := collision.get_collider() as CreatureBattleTemplate
		if collided_creature != null and _process_target(collided_creature):
			return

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

func _process_target(body: CreatureBattleTemplate) -> bool:
	if body in _hit_targets:
		return false
	_hit_targets.append(body)
	body.creature_dados.receber_dano(attack.calcular_dano(caster, attack.damage))
	if attack.has_knockback:
		body.apply_knockback(direction * attack.knockback_force, attack.knockback_duration)
	if attack.attack_particle != null:
		var effect := attack.attack_particle.instantiate() as Node2D
		caster.get_parent().add_child(effect)
		effect.global_position = body.global_position
		var particles: Node = effect.get_child(0)
		if particles is GPUParticles2D:
			(particles as GPUParticles2D).finished.connect(effect.queue_free)
			(particles as GPUParticles2D).emitting = true
		elif particles is CPUParticles2D:
			(particles as CPUParticles2D).finished.connect(effect.queue_free)
			(particles as CPUParticles2D).emitting = true
	var stop := attack is not PiercingChargeAttack or _hit_targets.size() > (attack as PiercingChargeAttack).extra_targets
	if stop:
		caster.velocity = Vector2.ZERO
	return stop
