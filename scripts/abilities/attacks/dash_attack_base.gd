extends AttackBase
class_name DashAttackBase

@export var damage: int = 50
@export var attack_range: float = 120.0
@export var dash_speed: float = 420.0
@export var dash_duration: float = 0.3
@export var charge_time: float = 0.5
@export var knockback_force: float = 200.0
@export var knockback_duration: float = 0.2

func atacar(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> bool:
	if not is_instance_valid(usuario) or not is_instance_valid(alvo) or alvo.creature_dados == null or alvo.creature_dados.creature_current_hp <= 0:
		return false
	if usuario.global_position.distance_to(alvo.global_position) > attack_range:
		return false
	var action := Node.new()
	action.set_script(load("res://scripts/abilities/attacks/dash_attack_action.gd"))
	usuario.get_parent().add_child(action)
	action.configure(self, usuario, alvo, (alvo.global_position - usuario.global_position).normalized())
	return true
