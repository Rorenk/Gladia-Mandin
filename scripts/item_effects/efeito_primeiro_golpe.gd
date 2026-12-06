class_name EfeitoPrimeiroGolpe
extends ItemEffect
## Multiplica o dano do primeiro golpe que acertar na batalha (2.0 = dobra).

@export_range(1.0, 10.0, 0.1) var multiplicador: float = 2.0

# Estado da batalha atual. Seguro porque o efeito é duplicado por criatura.
var _usado := false

func modificar_dano_causado(ctx: HitContext) -> void:
	if _usado:
		return
	_usado = true
	ctx.dano = roundi(float(ctx.dano) * multiplicador)
