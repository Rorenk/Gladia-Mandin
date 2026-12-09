extends Area2D
class_name AttackHitbox

const ATTACK_EFFECTS := preload("res://scripts/abilities/attacks/attack_effects.gd")

var damage: int
var already_hit: Array[CreatureBattleTemplate] = []
var knockback_direction := Vector2.ZERO
var knockback_force := 0.0
var knockback_duration := 0.0
var velocity := Vector2.ZERO
var destroy_on_hit := true
## Zero keeps the default one-hit-per-target behavior; positive values allow timed repeat hits.
var repeat_hit_interval := 0.0
var caster: CreatureBattleTemplate
var homing_target: CreatureBattleTemplate
var homing_turn_rate := 0.0
var ricochets_remaining := 0
var ricochet_range := 220.0
var pierced_targets := 0
var hit_particle: PackedScene
var attack_texture: Texture2D
var attack_resource: AttackBase
var base_damage := 0
var _environment_hits: Dictionary = {}
var _last_hit_time: Dictionary = {}

func configurar_ataque(ataque: AttackBase, usuario: CreatureBattleTemplate, dano_base: int) -> void:
	attack_resource = ataque
	caster = usuario
	base_damage = dano_base

func hitbox_config(shape: Shape2D, dano: int, duration: float, texture: Texture2D) -> void:
	$AttackHitboxCollision.shape = shape
	if texture != null:
		$Sprite2D.texture = texture
		if velocity != Vector2.ZERO:
			$Sprite2D.rotation = velocity.angle()
	damage = dano
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	if not body_shape_entered.is_connected(_on_body_shape_entered):
		body_shape_entered.connect(_on_body_shape_entered)
	await get_tree().create_timer(maxf(duration, 0.01), false).timeout
	if is_instance_valid(self):
		queue_free()

func _physics_process(delta: float) -> void:
	if homing_turn_rate > 0.0:
		if not _alvo_homing_valido(homing_target):
			homing_target = _achar_alvo_homing()
	if homing_turn_rate > 0.0 and is_instance_valid(homing_target):
		var desired := (homing_target.global_position - global_position).normalized()
		if velocity.length() > 0.0:
			var current := velocity.normalized()
			var angle := current.angle_to(desired)
			var max_turn := deg_to_rad(homing_turn_rate) * delta
			velocity = current.rotated(clampf(angle, -max_turn, max_turn)) * velocity.length()
	if velocity == Vector2.ZERO:
		return
	var displacement := velocity * delta
	var collision := get_node_or_null("AttackHitboxCollision") as CollisionShape2D
	var step_size := 4.0
	if collision != null and collision.shape is CircleShape2D:
		step_size = maxf((collision.shape as CircleShape2D).radius * 0.75, 2.0)
	var steps := clampi(ceili(displacement.length() / step_size), 1, 64)
	var step := displacement / float(steps)
	for _step_index in steps:
		global_position += step
		_check_projectile_overlap()
		if is_queued_for_deletion():
			return

func _alvo_homing_valido(alvo_homing: CreatureBattleTemplate) -> bool:
	if not is_instance_valid(caster) or not is_instance_valid(alvo_homing):
		return false
	if alvo_homing == caster or alvo_homing.creature_dados == null or alvo_homing.creature_dados.creature_current_hp <= 0:
		return false
	return (alvo_homing.collision_layer & caster.inimigos_mask) != 0

func _achar_alvo_homing() -> CreatureBattleTemplate:
	if not is_instance_valid(caster):
		return null
	var melhor: CreatureBattleTemplate = null
	var menor_distancia: float = INF
	for node in get_tree().get_nodes_in_group("battle_creatures"):
		if not node is CreatureBattleTemplate or node == caster:
			continue
		var criatura := node as CreatureBattleTemplate
		if criatura.creature_dados == null or criatura.creature_dados.creature_current_hp <= 0 or (criatura.collision_layer & caster.inimigos_mask) == 0:
			continue
		var distancia := global_position.distance_squared_to(criatura.global_position)
		if distancia < menor_distancia:
			menor_distancia = distancia
			melhor = criatura
	return melhor

func _check_projectile_overlap() -> void:
	var collision := get_node_or_null("AttackHitboxCollision") as CollisionShape2D
	if collision == null or collision.shape == null or not is_inside_tree():
		return
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = collision.shape
	query.transform = collision.global_transform
	query.collision_mask = collision_mask
	query.collide_with_bodies = true
	query.collide_with_areas = false
	if is_instance_valid(caster):
		query.exclude = [caster.get_rid()]
	for result in get_world_2d().direct_space_state.intersect_shape(query, 16):
		var body := result.get("collider") as Node2D
		if body != null:
			_on_body_entered(body)
		if is_queued_for_deletion():
			return

func _on_body_entered(body: Node2D) -> void:
	if not body is CreatureBattleTemplate or body == caster:
		return
	var criatura := body as CreatureBattleTemplate
	if criatura.creature_dados == null or criatura.creature_dados.creature_current_hp <= 0:
		return
	var can_repeat_hit := repeat_hit_interval > 0.0
	var has_hit_before := already_hit.has(criatura)
	if has_hit_before and not can_repeat_hit:
		return
	var now := float(Time.get_ticks_msec()) / 1000.0
	var creature_id := criatura.get_instance_id()
	if has_hit_before and now - float(_last_hit_time.get(creature_id, -INF)) < repeat_hit_interval:
		return
	if not has_hit_before:
		already_hit.append(criatura)
	_last_hit_time[creature_id] = now
	var dano_impacto := damage
	var forca_recuo := knockback_force
	var foi_critico := false
	if attack_resource != null and is_instance_valid(caster):
		var impacto := attack_resource.calcular_impacto(caster, base_damage, knockback_force, knockback_duration)
		dano_impacto = impacto["damage"]
		forca_recuo = impacto["knockback_force"]
		knockback_duration = impacto["knockback_duration"]
		foi_critico = impacto["critical"]

	if is_instance_valid(caster):
		caster.aplicar_dano_de_ataque(criatura, attack_resource, dano_impacto, foi_critico)
	else:
		criatura.creature_dados.receber_dano(dano_impacto)
	if forca_recuo > 0.0 and knockback_direction != Vector2.ZERO and criatura.creature_dados.creature_current_hp > 0:
		criatura.apply_knockback(knockback_direction * forca_recuo, knockback_duration, dano_impacto)
	_spawn_attack_particle(global_position)

	if ricochets_remaining > 0:
		ricochets_remaining -= 1
		var proximo := _achar_alvo_ricochete()
		if proximo != null:
			homing_target = proximo
			homing_turn_rate = 10000.0
			velocity = (proximo.global_position - global_position).normalized() * maxf(velocity.length(), 1.0)
			return
	if pierced_targets > 0:
		pierced_targets -= 1
		return
	if destroy_on_hit:
		queue_free()

func _on_body_shape_entered(body_rid: RID, body: Node2D, _body_shape_index: int, _local_shape_index: int) -> void:
	if body is CreatureBattleTemplate or body == caster:
		return
	var hit_key := str(body_rid)
	if _environment_hits.has(hit_key):
		return
	var controller := get_tree().get_first_node_in_group("environment_destruction_controllers")
	if controller == null:
		return
	var dano_objeto := attack_resource.calcular_dano(caster, base_damage) if attack_resource != null else damage
	if bool(controller.call("apply_impact", body, body_rid, maxi(dano_objeto, 1), global_position)):
		_environment_hits[hit_key] = true
		_spawn_attack_particle(body.global_position)
		if destroy_on_hit:
			queue_free()

func _achar_alvo_ricochete() -> CreatureBattleTemplate:
	var melhor: CreatureBattleTemplate
	var menor_distancia := INF
	for node in get_tree().get_nodes_in_group("battle_creatures"):
		if not node is CreatureBattleTemplate or node == caster:
			continue
		var criatura := node as CreatureBattleTemplate
		if criatura.creature_dados == null or criatura.creature_dados.creature_current_hp <= 0 or criatura in already_hit:
			continue
		if is_instance_valid(caster) and (criatura.collision_layer & caster.inimigos_mask) == 0:
			continue
		var distancia := global_position.distance_squared_to(criatura.global_position)
		if distancia > ricochet_range * ricochet_range:
			continue
		if distancia < menor_distancia:
			menor_distancia = distancia
			melhor = criatura
	return melhor

func _spawn_attack_particle(posicao: Vector2) -> void:
	ATTACK_EFFECTS.spawn(hit_particle, get_parent(), posicao)
