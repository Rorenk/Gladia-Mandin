class_name EfeitoSacrificioMobilidade
extends ItemEffect

@export_range(0.0, 3.0, 0.05) var bonus_defesa: float = 0.60
@export_range(0, 1000, 1) var bonus_defesa_minimo: int = 20
@export_range(0.0, 3.0, 0.05) var bonus_dano: float = 0.50

func modificar_atributos(dados: CreatureResource) -> void:
	dados.creature_speed = 0
	var defesa_atual := maxi(dados.creature_defense, 0)
	var bonus := maxi(roundi(float(defesa_atual) * bonus_defesa), bonus_defesa_minimo)
	dados.creature_defense = defesa_atual + bonus

func modificar_dano_causado(ctx: HitContext) -> void:
	ctx.dano = roundi(float(ctx.dano) * (1.0 + bonus_dano))

func ao_equipar(criatura: CreatureBattleTemplate) -> void:
	criatura.movimento_bloqueado = true
	criatura.velocity = Vector2.ZERO

func ao_remover(criatura: CreatureBattleTemplate) -> void:
	criatura.movimento_bloqueado = false
