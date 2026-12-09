class_name EfeitoProjetilPerseguidor
extends ItemEffect

@export_range(0.0, 1.0, 0.01) var reducao_dano: float = 0.30
@export_range(30.0, 1080.0, 1.0) var velocidade_rastreamento: float = 300.0

func modificar_projetil(projetil: AttackHitbox, criatura: CreatureBattleTemplate) -> void:
	if not _ataque_e_projetil(projetil.attack_resource):
		return
	projetil.caster = criatura
	projetil.homing_target = criatura.alvo
	projetil.homing_turn_rate = maxf(projetil.homing_turn_rate, velocidade_rastreamento)

func modificar_dano_causado(ctx: HitContext) -> void:
	if _ataque_e_projetil(ctx.ataque):
		ctx.dano = maxi(roundi(float(ctx.dano) * (1.0 - reducao_dano)), 0)

func _ataque_e_projetil(ataque: AttackBase) -> bool:
	return ataque is ProjectileAttackBase or ataque is RangedBaseAttack or ataque is RingAttack or ataque is CreepingEyesAttack
