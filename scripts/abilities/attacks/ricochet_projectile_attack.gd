extends ProjectileAttackBase
class_name RicochetProjectileAttack

@export_range(1, 8, 1) var ricochet_count: int = 2
@export var ricochet_range: float = 220.0

func atacar(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> bool:
	if not alvo_no_alcance(usuario, alvo):
		return false
	var projetil := criar_projetil(usuario, alvo, direcao_para(usuario, alvo))
	projetil.ricochets_remaining = ricochet_count
	projetil.ricochet_range = ricochet_range
	projetil.homing_turn_rate = 10000.0
	projetil.homing_target = alvo
	usuario.modificar_projetil(projetil)
	return true
