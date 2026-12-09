extends Node2D
class_name EyeBeamAction

const HITBOX_SCENE: PackedScene = preload("res://scenes/attack_hitbox.tscn")
const ATTACK_EFFECTS := preload("res://scripts/abilities/attacks/attack_effects.gd")

var attack: EyeBeamAttack
var caster: CreatureBattleTemplate
var target: CreatureBattleTemplate
var _eye: Sprite2D
var _front: AttackHitbox
var _cast_elapsed := 0.0
var _fired := false
var _direction := 1.0
var _beam_origin := Vector2.ZERO

func configure(data: EyeBeamAttack, user: CreatureBattleTemplate, enemy: CreatureBattleTemplate) -> void:
	attack = data
	caster = user
	target = enemy
	_direction = -1.0 if target.global_position.x < caster.global_position.x else 1.0
	global_position = caster.global_position
	_beam_origin = Vector2(_direction * 20.0, 0.0)
	_eye = Sprite2D.new()
	_eye.texture = attack.attack_texture
	_eye.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_eye.scale = Vector2.ONE * 3.0
	_eye.z_index = 100
	_eye.z_as_relative = false
	_eye.position = Vector2(_direction * 20.0, -attack.eye_height)
	add_child(_eye)
	ATTACK_EFFECTS.play_sound(attack.cast_sound, get_parent(), _eye.global_position)
	ATTACK_EFFECTS.spawn(attack.attack_particle, get_parent(), _eye.global_position)
	queue_redraw()

func _process(delta: float) -> void:
	if not is_instance_valid(caster) or caster.creature_dados == null or caster.creature_dados.creature_current_hp <= 0:
		queue_free()
		return
	if not _fired:
		_cast_elapsed += delta
		if is_instance_valid(_eye):
			var pulse := 1.0 + sin(_cast_elapsed * 15.0) * 0.12
			_eye.scale = Vector2.ONE * 3.0 * pulse
		if _cast_elapsed >= attack.cast_time:
			_fire_beam()
	else:
		if not is_instance_valid(_front):
			queue_free()
			return
		var screen_position := get_viewport().get_canvas_transform() * _front.global_position
		var screen_width := get_viewport_rect().size.x
		if screen_position.x < -80.0 or screen_position.x > screen_width + 80.0:
			queue_free()
	queue_redraw()

func _fire_beam() -> void:
	_fired = true
	if not is_instance_valid(_eye) or not is_instance_valid(caster):
		queue_free()
		return
	_eye.modulate = Color(0.78, 1.0, 1.0, 1.0)
	_eye.scale = Vector2.ONE * 3.4
	ATTACK_EFFECTS.play_sound(attack.fire_sound, get_parent(), _eye.global_position)
	ATTACK_EFFECTS.spawn(attack.attack_particle, get_parent(), _eye.global_position)
	_front = HITBOX_SCENE.instantiate() as AttackHitbox
	if _front == null:
		queue_free()
		return
	_front.configurar_ataque(attack, caster, attack.damage)
	_front.caster = caster
	_front.hit_particle = attack.attack_particle
	_front.collision_layer = 0
	_front.collision_mask = caster.inimigos_mask
	_front.destroy_on_hit = false
	_front.velocity = Vector2(_direction * attack.beam_speed, 0.0)
	_front.knockback_direction = Vector2(_direction, -0.12).normalized()
	_front.knockback_force = attack.knockback_force if attack.has_knockback else 0.0
	_front.knockback_duration = attack.knockback_duration
	_front.repeat_hit_interval = 0.14
	_front.z_index = 101
	_front.z_as_relative = false
	add_child(_front)
	_front.global_position = global_position + _beam_origin
	var hit_shape := RectangleShape2D.new()
	hit_shape.size = Vector2(attack.beam_width, attack.beam_width)
	_front.hitbox_config(hit_shape, attack.damage, 30.0, null)

func _draw() -> void:
	if attack == null:
		return
	var eye_point := Vector2(_direction * 20.0, -attack.eye_height)
	if not _fired:
		var pulse := 0.5 + 0.5 * sin(_cast_elapsed * 16.0)
		draw_line(eye_point, _beam_origin, Color(0.78, 1.0, 1.0, 0.55 + pulse * 0.4), 4.0, true)
		for index in range(4):
			var angle := _cast_elapsed * 3.0 + float(index) * TAU / 4.0
			var spark := eye_point + Vector2.RIGHT.rotated(angle) * (14.0 + pulse * 6.0)
			draw_line(spark, spark + Vector2.RIGHT.rotated(angle) * 5.0, Color(0.78, 1.0, 1.0, 0.85), 2.0, true)
		return
	if not is_instance_valid(_front):
		return
	var front_position := _front.global_position - global_position
	# Draw only the bright beam line; collision and damage stay at its moving tip.
	draw_line(eye_point, _beam_origin, Color(0.85, 1.0, 1.0, 1.0), 4.0, true)
	draw_line(_beam_origin, front_position, Color(0.78, 1.0, 1.0, 1.0), 7.0, true)

