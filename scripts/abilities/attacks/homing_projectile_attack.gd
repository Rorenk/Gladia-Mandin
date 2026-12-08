extends ProjectileAttackBase
class_name HomingProjectileAttack

@export_range(0.0, 1080.0, 1.0) var turn_rate_degrees: float = 240.0

func atacar(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> bool:
	if not alvo_no_alcance(usuario, alvo):
		return false
	var direcao := direcao_para(usuario, alvo)
	var projetil := criar_projetil(usuario, alvo, direcao)
	projetil.homing_target = alvo
	projetil.homing_turn_rate = turn_rate_degrees
	usuario.modificar_projetil(projetil)
	return true
