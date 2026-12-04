extends AttackBase
class_name LandMineAttack

@export var damage: int = 45
@export var attack_range: float = 160.0
@export var mine_speed: float = 120.0
@export var arm_delay: float = 0.45
@export var mine_lifetime: float = 8.0
@export var trigger_radius: float = 12.0
@export var explosion_radius: float = 52.0
@export var knockback_force: float = 160.0
@export var knockback_duration: float = 0.15

const MINE_SCENE_PATH := "res://scenes/attack_mine.tscn"

func atacar(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> bool:
	if not is_instance_valid(alvo) or usuario.global_position.distance_to(alvo.global_position) > attack_range:
		return false
	var mine_scene := load(MINE_SCENE_PATH) as PackedScene
	if mine_scene == null:
		push_error("Não foi possível carregar a cena da mina: " + MINE_SCENE_PATH)
		return false
	var mine := mine_scene.instantiate() as AttackMine
	mine.configure(self, usuario, (alvo.global_position - usuario.global_position).normalized())
	usuario.get_parent().add_child(mine)
	mine.global_position = usuario.global_position
	mine.armar()
	return true
