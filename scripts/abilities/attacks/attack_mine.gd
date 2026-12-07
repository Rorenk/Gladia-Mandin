extends Area2D
class_name AttackMine

const ATTACK_EFFECTS := preload("res://scripts/abilities/attacks/attack_effects.gd")

var attack: LandMineAttack
var caster: CreatureBattleTemplate
var _armed := false
var _exploded := false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func configure(data: LandMineAttack, user: CreatureBattleTemplate) -> void:
	attack = data
	caster = user

func _on_body_entered(body: Node2D) -> void:
	if not _armed or _exploded or body == caster or not body is CreatureBattleTemplate:
		return
	var target := body as CreatureBattleTemplate
	if target.creature_dados == null or target.creature_dados.creature_current_hp <= 0:
		return
	_explode()

func _explode() -> void:
	if _exploded or attack == null:
		return
	_exploded = true
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = attack.explosion_radius
	query.shape = circle
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = (caster.inimigos_mask | 1) if is_instance_valid(caster) else 0
	query.collide_with_bodies = true
	query.collide_with_areas = false
	var hit_targets: Dictionary = {}
	var hit_environment: Dictionary = {}
	var controller := get_tree().get_first_node_in_group("environment_destruction_controllers")
	for result in get_world_2d().direct_space_state.intersect_shape(query, 32):
		var body: Object = result.get("collider")
		if body is CreatureBattleTemplate:
			var target := body as CreatureBattleTemplate
			if target == caster or target.creature_dados == null or target.creature_dados.creature_current_hp <= 0:
				continue
			var target_id := target.get_instance_id()
			if hit_targets.has(target_id):
				continue
			hit_targets[target_id] = true
			var base_knockback := attack.knockback_force if attack.has_knockback else 0.0
			var impact := attack.calcular_impacto(caster, attack.damage, base_knockback, attack.knockback_duration)
			if is_instance_valid(caster):
				caster.aplicar_dano_de_ataque(target, attack, impact["damage"], impact["critical"])
			else:
				target.creature_dados.receber_dano(impact["damage"])
			if impact["knockback_force"] > 0.0 and target.creature_dados.creature_current_hp > 0:
				var direction := (target.global_position - global_position).normalized()
				target.apply_knockback(direction * impact["knockback_force"], impact["knockback_duration"], impact["damage"])
		elif controller != null:
			var body_rid: RID = result.get("rid", RID())
			var body_key := str(body_rid)
			if hit_environment.has(body_key):
				continue
			if bool(controller.call("apply_impact", body, body_rid, maxi(attack.calcular_dano(caster, attack.damage), 1), global_position)):
				hit_environment[body_key] = true

	ATTACK_EFFECTS.spawn(attack.attack_particle, get_parent(), global_position)
	queue_free()

func armar() -> void:
	if attack == null:
		queue_free()
		return
	var collision := $CollisionShape2D as CollisionShape2D
	var circle := CircleShape2D.new()
	circle.radius = maxf(attack.trigger_radius, 1.0)
	collision.shape = circle
	$Sprite2D.texture = attack.attack_texture
	$Sprite2D.scale = Vector2.ONE * maxf(attack.trigger_radius / 8.0, 1.0)
	collision_layer = 0
	collision_mask = caster.inimigos_mask if is_instance_valid(caster) else 0
	await get_tree().create_timer(maxf(attack.arm_delay, 0.0)).timeout
	if not is_instance_valid(self) or _exploded:
		return
	_armed = true
	await get_tree().physics_frame
	if not is_instance_valid(self):
		return
	if _enemy_in_trigger_range():
		_explode()
		return
	await get_tree().create_timer(maxf(attack.mine_lifetime, 0.1)).timeout
	if is_instance_valid(self) and not _exploded:
		queue_free()

func _enemy_in_trigger_range() -> bool:
	if not is_instance_valid(caster):
		return false
	var query := PhysicsShapeQueryParameters2D.new()
	var circle := CircleShape2D.new()
	circle.radius = maxf(attack.trigger_radius, 1.0)
	query.shape = circle
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = caster.inimigos_mask
	query.collide_with_bodies = true
	query.collide_with_areas = false
	for result in get_world_2d().direct_space_state.intersect_shape(query, 32):
		var target := result.get("collider") as CreatureBattleTemplate
		if target != null and target != caster and target.creature_dados != null and target.creature_dados.creature_current_hp > 0:
			return true
	return false
