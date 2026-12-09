extends AttackBase
class_name EyeBeamAttack

@export var damage: int = 68
@export var attack_range: float = 360.0
@export var cast_time: float = 0.9
@export var beam_speed: float = 140.0
@export var beam_width: float = 26.0
@export var eye_height: float = 48.0
@export var knockback_force: float = 145.0
@export var knockback_duration: float = 0.22

const ACTION_SCENE: PackedScene = preload("res://scenes/eye_beam_action.tscn")

func atacar(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> bool:
	if not is_instance_valid(usuario) or not is_instance_valid(alvo):
		return false
	if alvo.creature_dados == null or alvo.creature_dados.creature_current_hp <= 0:
		return false
	if usuario.global_position.distance_to(alvo.global_position) > attack_range:
		return false
	var action := ACTION_SCENE.instantiate() as EyeBeamAction
	if action == null:
		return false
	usuario.get_parent().add_child(action)
	action.configure(self, usuario, alvo)
	return true
