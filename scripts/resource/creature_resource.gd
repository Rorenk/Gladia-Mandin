extends Resource
class_name CreatureResource

signal hp_changed
signal defeated
signal damage_received(amount: int)
signal damage_event(amount: int, category: String)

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
@export_range(0, 1000000, 1) var evolution_requirement_form_2: int = 0
@export var evolution_form_2: CreatureResource
@export_range(0, 1000000, 1) var evolution_requirement_form_3: int = 0
@export var evolution_form_3: CreatureResource
var reducao_cooldown_mobilias: float = 0.0
@export_range(0.0, 0.9, 0.005) var reducao_cooldown_treinada: float = 0.0
var evolution_base_path: String = ""
var evolution_visual_path: String = ""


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
	var atributos := atributos_com_bonus_evolucao()
	return GameState.texto_sem_acentos("%s\nHP %d  ATQ %d  DEF %d  VEL %d  SORTE %d" % [creature_name, atributos["hp"], atributos["ataque"], atributos["defesa"], atributos["velocidade"], atributos["sorte"]])

func get_summary() -> String:
	return get_resumo()

func soma_atributos_treinados() -> int:
	return maxi(creature_max_hp, 0) * 0.2 + maxi(creature_attack, 0) + maxi(creature_defense, 0) + maxi(creature_speed, 0) * 0.5 + maxi(creature_luck, 0)

func multiplicador_evolucao() -> float:
	match creature_form:
		2:
			return 1.1
		3:
			return 1.3
	return 1.0

func atributos_com_bonus_evolucao() -> Dictionary:
	var multiplicador := multiplicador_evolucao()
	return {
		"hp": roundi(creature_max_hp * multiplicador),
		"ataque": roundi(creature_attack * multiplicador),
		"defesa": roundi(creature_defense * multiplicador),
		"velocidade": roundi(creature_speed * multiplicador),
		"sorte": roundi(creature_luck * multiplicador),
	}

func proxima_forma_evolutiva() -> CreatureResource:
	var alvo: CreatureResource = null
	var requisito := 0
	match creature_form:
		1:
			alvo = evolution_form_2
			requisito = evolution_requirement_form_2
		2:
			alvo = evolution_form_3
			requisito = evolution_requirement_form_3
	if alvo == null or requisito <= 0 or soma_atributos_treinados() < requisito:
		return null
	return alvo

func aplicar_identidade_da_forma(alvo: CreatureResource) -> void:
	if alvo == null:
		return
	if evolution_base_path.is_empty():
		evolution_base_path = resource_path
	creature_name = alvo.creature_name
	creature_form = alvo.creature_form
	creature_sprite_sheet = alvo.creature_sprite_sheet
	basic_attack = alvo.basic_attack
	evolution_visual_path = alvo.resource_path
	creature_current_hp = mini(creature_current_hp, creature_max_hp)

func inicializar() -> void:
	creature_current_hp = creature_max_hp

func receber_dano(quantidade: int, categoria: String = "normal") -> int:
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
		damage_event.emit(dano_aplicado, categoria)
	if creature_current_hp == 0:
		defeated.emit()
	return dano_aplicado



func curar(quantidade: int) -> void:
	creature_current_hp = min(creature_max_hp, creature_current_hp + quantidade)
	hp_changed.emit()

func receber_afeito(quantidade: int) -> void:
	creature_affection = clamp(creature_affection + quantidade, -100, 100) 
