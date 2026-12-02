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




## Primeiro frame da animação de idle (ou da primeira animação), para ícones de UI.
func get_icone() -> Texture2D:
	if creature_sprite_sheet == null:
		return null
	var nomes := creature_sprite_sheet.get_animation_names()
	if nomes.is_empty():
		return null
	var anim: StringName = &"idle" if creature_sprite_sheet.has_animation(&"idle") else StringName(nomes[0])
	if creature_sprite_sheet.get_frame_count(anim) == 0:
		return null
	return creature_sprite_sheet.get_frame_texture(anim, 0)

## Resumo em texto dos status, para tooltips e HUDs.
func get_resumo() -> String:
	return "%s\nHP %d  ATQ %d  DEF %d  VEL %d" % [creature_name, creature_max_hp, creature_attack, creature_defense, creature_speed]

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
