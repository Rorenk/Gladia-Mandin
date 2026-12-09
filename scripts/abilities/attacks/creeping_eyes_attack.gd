extends AttackBase
class_name CreepingEyesAttack

@export var damage: int = 16
@export var attack_range: float = 300.0
@export_range(2, 6, 1) var eye_count: int = 3
@export var cast_time: float = 0.38
@export var rush_speed: float = 340.0
@export var rush_distance: float = 460.0
@export var eye_spacing: float = 28.0
@export var launch_interval: float = 0.09
@export var knockback_force: float = 55.0
@export var knockback_duration: float = 0.12

const ACTION_SCENE: PackedScene = preload("res://scenes/creeping_eyes_action.tscn")

func atacar(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> bool:
	if not is_instance_valid(usuario) or not is_instance_valid(alvo):
		return false
	if alvo.creature_dados == null or alvo.creature_dados.creature_current_hp <= 0:
		return false
	if usuario.global_position.distance_to(alvo.global_position) > attack_range:
		return false
	var action := ACTION_SCENE.instantiate() as CreepingEyesAction
	if action == null:
		return false
	usuario.get_parent().add_child(action)
	action.configure(self, usuario, alvo)
	return true
