class_name EfeitoFuriaCrescente
extends ItemEffect

@export_range(0.1, 30.0, 0.1) var intervalo_segundos: float = 3.0
@export_range(0.001, 0.25, 0.001) var bonus_por_intervalo: float = 0.01

var _tempo_acumulado := 0.0
var _acumulacoes := 0

func ao_equipar(_criatura: CreatureBattleTemplate) -> void:
	_tempo_acumulado = 0.0
	_acumulacoes = 0

func processar_batalha(delta: float, criatura: CreatureBattleTemplate) -> void:
	if criatura.creature_dados == null or criatura.creature_dados.creature_current_hp <= 0:
		return
	_tempo_acumulado += delta
	while _tempo_acumulado >= intervalo_segundos:
		_tempo_acumulado -= intervalo_segundos
		_acumulacoes += 1

func modificar_dano_causado(ctx: HitContext) -> void:
	if _acumulacoes <= 0:
		return
	ctx.dano = roundi(float(ctx.dano) * (1.0 + bonus_por_intervalo * float(_acumulacoes)))

func ao_encerrar_batalha(_criatura: CreatureBattleTemplate) -> void:
	_tempo_acumulado = 0.0
	_acumulacoes = 0
