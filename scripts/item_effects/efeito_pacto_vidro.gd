class_name EfeitoPactoVidro
extends ItemEffect

@export_range(0.0, 0.9, 0.01) var reducao_vida: float = 0.50
@export_range(0.0, 3.0, 0.05) var bonus_dano: float = 0.50

func modificar_atributos(dados: CreatureResource) -> void:
	dados.creature_max_hp = maxi(roundi(float(dados.creature_max_hp) * (1.0 - reducao_vida)), 1)
	dados.creature_current_hp = clampi(dados.creature_current_hp, 0, dados.creature_max_hp)

func modificar_dano_causado(ctx: HitContext) -> void:
	ctx.dano = roundi(float(ctx.dano) * (1.0 + bonus_dano))
