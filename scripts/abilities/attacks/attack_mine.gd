extends Area2D
class_name AttackMine

var attack: LandMineAttack
var caster: CreatureBattleTemplate
var launch_velocity := Vector2.ZERO
var _armed := false
var _exploded := false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	body_entered.connect(_on_body_entered)

func configure(data: LandMineAttack, user: CreatureBattleTemplate, direction: Vector2) -> void:
	attack = data
	caster = user
	launch_velocity = direction * data.mine_speed

func _physics_process(delta: float) -> void:
	if not _armed:
		global_position += launch_velocity * delta
		launch_velocity = launch_velocity.move_toward(Vector2.ZERO, attack.mine_speed * delta * 2.5)

func _on_body_entered(body: Node2D) -> void:
	if _armed and not _exploded and body is CreatureBattleTemplate and body != caster:
		_explode()

func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = attack.explosion_radius
	query.shape = circle
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = caster.inimigos_mask if is_instance_valid(caster) else 0
	query.collide_with_bodies = true
	query.collide_with_areas = false
	for result in get_world_2d().direct_space_state.intersect_shape(query, 32):
		var target := result.collider as CreatureBattleTemplate
		if target == null:
			continue
		target.creature_dados.receber_dano(attack.calcular_dano(caster, attack.damage))
		if attack.has_knockback:
			var direction := (target.global_position - global_position).normalized()
			target.apply_knockback(direction * attack.knockback_force, attack.knockback_duration)
	if attack.attack_particle != null:
		var effect := attack.attack_particle.instantiate() as Node2D
		get_parent().add_child(effect)
		effect.global_position = global_position
		var particles: Node = effect.get_child(0)
		if particles is GPUParticles2D:
			(particles as GPUParticles2D).finished.connect(effect.queue_free)
			(particles as GPUParticles2D).emitting = true
		elif particles is CPUParticles2D:
			(particles as CPUParticles2D).finished.connect(effect.queue_free)
			(particles as CPUParticles2D).emitting = true
	queue_free()

func armar() -> void:
	var collision := $CollisionShape2D as CollisionShape2D
	var circle := CircleShape2D.new()
	circle.radius = attack.trigger_radius
	collision.shape = circle
	$Sprite2D.texture = attack.attack_texture
	$Sprite2D.scale = Vector2.ONE * maxf(attack.trigger_radius / 8.0, 1.0)
	collision_layer = 0
	collision_mask = caster.inimigos_mask
	await get_tree().create_timer(attack.arm_delay).timeout
	if not is_instance_valid(self):
		return
	launch_velocity = Vector2.ZERO
	_armed = true
	await get_tree().physics_frame
	if _enemy_in_trigger_range():
		_explode()
		return
	await get_tree().create_timer(attack.mine_lifetime).timeout
	if is_instance_valid(self) and not _exploded:
		queue_free()

func _enemy_in_trigger_range() -> bool:
	if not is_instance_valid(caster):
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = attack.trigger_radius
	query.shape = circle
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = caster.inimigos_mask
	query.collide_with_bodies = true
	query.collide_with_areas = false
	return not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()
