extends AttackBase
class_name CircularBlastAttack

@export var damage: int = 35
@export var attack_range: float = 90.0
@export var knockback_force: float = 120.0
@export var knockback_duration: float = 0.15

const HITBOX_SCENE: PackedScene = preload("res://scenes/attack_hitbox.tscn")

func atacar(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> bool:
	if not is_instance_valid(alvo) or usuario.global_position.distance_to(alvo.global_position) > attack_range:
		return false
	var hitbox := HITBOX_SCENE.instantiate() as AttackHitbox
	hitbox.configurar_ataque(self, usuario, damage)
	var shape := hitbox_shape.duplicate(true) as Shape2D if hitbox_shape != null else CircleShape2D.new()
	if shape is CircleShape2D:
		(shape as CircleShape2D).radius = attack_range
	hitbox.caster = usuario
	hitbox.hit_particle = attack_particle
	hitbox.collision_layer = 0
	hitbox.collision_mask = usuario.inimigos_mask
	hitbox.destroy_on_hit = false
	if has_knockback:
		hitbox.knockback_direction = (alvo.global_position - usuario.global_position).normalized()
		hitbox.knockback_force = knockback_force
		hitbox.knockback_duration = knockback_duration
	usuario.get_parent().add_child(hitbox)
	hitbox.global_position = usuario.global_position
	hitbox.hitbox_config(shape, damage, maxf(hitbox_duration, 0.2), attack_texture)
	return true
