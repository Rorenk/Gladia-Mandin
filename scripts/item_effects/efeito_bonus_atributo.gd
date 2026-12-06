class_name EfeitoBonusAtributo
extends ItemEffect
## Aumenta um atributo do mandinho em uma porcentagem (aplicado só na batalha,
## na cópia dos dados: o mandinho em si não é alterado).

@export_enum("creature_max_hp", "creature_attack", "creature_defense", "creature_speed", "creature_luck") var atributo: String = "creature_max_hp"
@export_range(0.0, 2.0, 0.01) var percentual: float = 0.10

func modificar_atributos(dados: CreatureResource) -> void:
	var atual = dados.get(atributo)
	if atual == null:
		push_warning("CreatureResource não tem o atributo '%s'" % atributo)
		return
	var bonus := roundi(float(atual) * percentual)
	if percentual > 0.0:
		bonus = maxi(bonus, 1)
	dados.set(atributo, atual + bonus)
