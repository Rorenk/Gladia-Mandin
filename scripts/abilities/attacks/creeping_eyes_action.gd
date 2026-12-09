extends Node
class_name CreepingEyesAction

const HITBOX_SCENE: PackedScene = preload("res://scenes/attack_hitbox.tscn")
const ATTACK_EFFECTS := preload("res://scripts/abilities/attacks/attack_effects.gd")

var attack: CreepingEyesAttack
var caster: CreatureBattleTemplate
var target: CreatureBattleTemplate
var _eyes: Array[AttackHitbox] = []
var _cast_tweens: Array[Tween] = []

func configure(data: CreepingEyesAttack, user: CreatureBattleTemplate, enemy: CreatureBattleTemplate) -> void:
	attack = data
	caster = user
	target = enemy
	_spawn_eyes()
	ATTACK_EFFECTS.play_sound(attack.cast_sound, get_parent(), _center_position())
	_run()

func _center_position() -> Vector2:
	if _eyes.is_empty():
		return caster.global_position if is_instance_valid(caster) else Vector2.ZERO
	return _eyes[0].global_position

func _spawn_eyes() -> void:
	if not is_instance_valid(caster) or not is_instance_valid(target):
		return
	var direction := (target.global_position - caster.global_position).normalized()
	if direction == Vector2.ZERO:
		direction = Vector2.RIGHT
	var lateral := direction.orthogonal()
	var distance := caster.global_position.distance_to(target.global_position)
	var ahead := minf(maxf(distance * 0.4, 48.0), 105.0)
	var center := caster.global_position + direction * ahead
	var circle := CircleShape2D.new()
	circle.radius = maxf((attack.hitbox_shape as CircleShape2D).radius if attack.hitbox_shape is CircleShape2D else 9.0, 8.0)
	for index in range(attack.eye_count):
		var eye := HITBOX_SCENE.instantiate() as AttackHitbox
		if eye == null:
			continue
		eye.configurar_ataque(attack, caster, attack.damage)
		eye.caster = caster
		eye.hit_particle = attack.attack_particle
		eye.attack_texture = attack.attack_texture
		eye.collision_layer = 0
		eye.collision_mask = 0
		eye.z_index = 100
		eye.z_as_relative = false
		eye.velocity = Vector2.ZERO
		eye.destroy_on_hit = true
		var collision := eye.get_node("AttackHitboxCollision") as CollisionShape2D
		collision.shape = circle.duplicate(true)
		collision.disabled = true
		var sprite := eye.get_node("Sprite2D") as Sprite2D
		sprite.texture = attack.attack_texture
		sprite.visible = true
		sprite.scale = Vector2.ONE * 3.0
		sprite.z_index = 1
		sprite.z_as_relative = false
		sprite.modulate = Color(0.75, 0.95, 1.0, 1.0)
		get_parent().add_child(eye)
		var offset := float(index) - float(attack.eye_count - 1) * 0.5
		eye.global_position = center + lateral * offset * attack.eye_spacing
		_eyes.append(eye)
		ATTACK_EFFECTS.spawn(attack.attack_particle, get_parent(), eye.global_position)
		var tween := create_tween().set_loops()
		tween.set_parallel(true)
		tween.tween_property(sprite, "scale", Vector2.ONE * 3.5, 0.16).set_trans(Tween.TRANS_SINE)
		tween.tween_property(sprite, "position:y", -5.0, 0.16).set_trans(Tween.TRANS_SINE)
		tween.chain().tween_property(sprite, "scale", Vector2.ONE * 3.0, 0.16).set_trans(Tween.TRANS_SINE)
		tween.parallel().tween_property(sprite, "position:y", 0.0, 0.16).set_trans(Tween.TRANS_SINE)
		_cast_tweens.append(tween)

func _run() -> void:
	if _eyes.is_empty():
		queue_free()
		return
	await get_tree().create_timer(maxf(attack.cast_time, 0.01)).timeout
	if not is_instance_valid(caster) or caster.creature_dados == null or caster.creature_dados.creature_current_hp <= 0:
		_cleanup_unlaunched_eyes()
		queue_free()
		return
	for tween in _cast_tweens:
		if tween.is_valid():
			tween.kill()
	_cast_tweens.clear()
	var target_point := target.global_position if is_instance_valid(target) else Vector2.INF
	if target_point == Vector2.INF:
		_cleanup_unlaunched_eyes()
		queue_free()
		return
	ATTACK_EFFECTS.play_sound(attack.fire_sound, get_parent(), target_point)
	for eye in _eyes:
		if not is_instance_valid(eye):
			continue
		var direction := (target_point - eye.global_position).normalized()
		if direction == Vector2.ZERO:
			direction = Vector2.RIGHT
		eye.configurar_ataque(attack, caster, attack.damage)
		eye.hit_particle = attack.attack_particle
		eye.attack_texture = attack.attack_texture
		eye.velocity = direction * attack.rush_speed
		eye.z_index = 100
		eye.z_as_relative = false
		eye.knockback_direction = direction
		eye.knockback_force = attack.knockback_force if attack.has_knockback else 0.0
		eye.knockback_duration = attack.knockback_duration
		eye.collision_mask = caster.inimigos_mask
		caster.modificar_projetil(eye)
		var sprite := eye.get_node("Sprite2D") as Sprite2D
		sprite.rotation = direction.angle()
		sprite.scale = Vector2.ONE * 3.0
		(eye.get_node("AttackHitboxCollision") as CollisionShape2D).disabled = false
		ATTACK_EFFECTS.spawn(attack.attack_particle, get_parent(), eye.global_position, direction.angle())
		eye.hitbox_config(attack.hitbox_shape if attack.hitbox_shape != null else CircleShape2D.new(), attack.damage, attack.rush_distance / maxf(attack.rush_speed, 1.0) + 0.1, attack.attack_texture)
		if attack.launch_interval > 0.0:
			await get_tree().create_timer(attack.launch_interval).timeout
	queue_free()

func _cleanup_unlaunched_eyes() -> void:
	for eye in _eyes:
		if is_instance_valid(eye) and eye.velocity == Vector2.ZERO:
			eye.queue_free()
