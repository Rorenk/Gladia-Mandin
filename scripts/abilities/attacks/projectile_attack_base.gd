extends AttackBase
class_name ProjectileAttackBase

@export var damage: int = 10
@export var attack_range: float = 250.0
@export var speed: float = 110.0
@export var knockback_force: float = 0.0
@export var knockback_duration: float = 0.0

const HITBOX_SCENE: PackedScene = preload("res://scenes/attack_hitbox.tscn")
const ATTACK_EFFECTS := preload("res://scripts/abilities/attacks/attack_effects.gd")

func criar_projetil(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate, direcao: Vector2) -> AttackHitbox:
	var hitbox := HITBOX_SCENE.instantiate() as AttackHitbox
	hitbox.configurar_ataque(self, usuario, damage)
	hitbox.caster = usuario
	hitbox.hit_particle = attack_particle
	hitbox.attack_texture = attack_texture
	hitbox.velocity = direcao * speed
	hitbox.collision_layer = 0
	hitbox.collision_mask = usuario.inimigos_mask
	hitbox.knockback_direction = direcao
	if has_knockback:
		hitbox.knockback_force = knockback_force
		hitbox.knockback_duration = knockback_duration
	usuario.modificar_projetil(hitbox)
	usuario.get_parent().add_child(hitbox)
	hitbox.global_position = usuario.global_position + direcao * 14.0
	hitbox.hitbox_config(hitbox_shape, damage, hitbox_duration, attack_texture)
	# Um efeito na saída deixa a rajada e o disparo visíveis mesmo antes do impacto.
	ATTACK_EFFECTS.spawn(attack_particle, usuario.get_parent(), hitbox.global_position, direcao.angle())
	return hitbox

func direcao_para(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> Vector2:
	return (alvo.global_position - usuario.global_position).normalized()

func alvo_no_alcance(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> bool:
	return is_instance_valid(alvo) and alvo.creature_dados != null and alvo.creature_dados.creature_current_hp > 0 and usuario.global_position.distance_to(alvo.global_position) <= attack_range
