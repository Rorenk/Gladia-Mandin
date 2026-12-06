extends Node

@onready var basic_attack_timer: Timer = $CreatureBasicAttackTimer

func inicializar(_attack: AttackBase) -> void:
	basic_attack_timer.one_shot = true

func can_use_basic_attack() -> bool:
	return basic_attack_timer.is_stopped()

func use_basic_attack(attack: AttackBase, usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> void:
	if not can_use_basic_attack(): return
	if attack != null and is_instance_valid(alvo) and attack.atacar(usuario, alvo):
		usuario.anim_ataque()   # 0,2 s no frame de ataque
		basic_attack_timer.start(usuario.cooldown_com_efeitos(attack.cooldown))

func todos_em_cooldown() -> bool:
	return not can_use_basic_attack()
