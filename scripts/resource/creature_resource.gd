extends Resource
class_name CreatureResource

signal hp_changed
signal defeated

var creature_affection: int = 0
var creature_current_hp: int

@export var basic_attack: AttackBase
@export var special_skill: SkillBase

@export var creature_sprite_sheet: SpriteFrames
@export var creature_name: String
@export var creature_max_hp: int
@export var creature_attack: int
@export var creature_defense: int 
@export var creature_special_attack: int
@export var creature_special_defense: int
@export var creature_speed: int
@export var creature_luck: int
@export var creature_form: int




func inicializar() -> void:
	creature_current_hp = creature_max_hp

func receber_dano(quantidade: int) -> void:
	if creature_current_hp <= 0:
		return
	creature_current_hp = max(0, creature_current_hp - quantidade)
	hp_changed.emit()
	if creature_current_hp == 0:
		defeated.emit()



func curar(quantidade: int) -> void:
	creature_current_hp = min(creature_max_hp, creature_current_hp + quantidade)
	hp_changed.emit()

func receber_afeito(quantidade: int) -> void:
	creature_affection = clamp(creature_affection + quantidade, -100, 100) 
