extends Resource
class_name CreatureResource

signal hp_changed
signal defeated
signal damage_received(amount: int)

var creature_affection: int = 0
var creature_current_hp: int
var next_from: CreatureResource

@export var basic_attack: AttackBase
@export var special_attack: SkillBase
@export var creature_sprite_sheet: SpriteFrames
@export var creature_name: String
@export var creature_max_hp: int
@export var creature_attack: int
@export var creature_defense: int 
@export var creature_speed: int
@export var creature_luck: int
@export var creature_form: int
var reducao_cooldown_mobilias: float = 0.0


## Ícone usado pelos inventários e pela UI. Prioriza idle e usa a primeira
## animação disponível como fallback para SpriteFrames com outro nome.
func get_icon() -> Texture2D:
	if creature_sprite_sheet == null:
		return null
	var animations := creature_sprite_sheet.get_animation_names()
	if animations.is_empty():
		return null
	var animation: StringName = &"idle" if creature_sprite_sheet.has_animation(&"idle") else StringName(animations[0])
	if creature_sprite_sheet.get_frame_count(animation) == 0:
		return null
	return creature_sprite_sheet.get_frame_texture(animation, 0)

## Nome legado usado pelos inventários existentes.
func get_icone() -> Texture2D:
	return get_icon()

func get_resumo() -> String:
	return "%s\nHP %d  ATQ %d  DEF %d  VEL %d" % [creature_name, creature_max_hp, creature_attack, creature_defense, creature_speed]

func get_summary() -> String:
	return get_resumo()

func inicializar() -> void:
	creature_current_hp = creature_max_hp

func receber_dano(quantidade: int) -> int:
	if creature_current_hp <= 0:
		return 0
	var defesa := maxf(float(creature_defense), 0.0)
	var dano_recebido := roundi(float(maxi(quantidade, 0)) * 100.0 / (100.0 + defesa))
	var vida_anterior := creature_current_hp
	creature_current_hp = max(0, creature_current_hp - dano_recebido)
	var dano_aplicado := vida_anterior - creature_current_hp
	hp_changed.emit()
	if dano_aplicado > 0:
		damage_received.emit(dano_aplicado)
	if creature_current_hp == 0:
		defeated.emit()
	return dano_aplicado



func curar(quantidade: int) -> void:
	creature_current_hp = min(creature_max_hp, creature_current_hp + quantidade)
	hp_changed.emit()

func receber_afeito(quantidade: int) -> void:
	creature_affection = clamp(creature_affection + quantidade, -100, 100) 
