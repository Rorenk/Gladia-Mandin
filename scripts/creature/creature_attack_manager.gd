extends Node

@onready var basic_attack_timer: Timer = $CreatureBasicAttackTimer
@onready var skill_timer: Timer = $CreatureSkillTimer

var _castando := false

func inicializar(skill: SkillBase, attack: AttackBase) -> void:
	skill_timer.one_shot = true
	basic_attack_timer.one_shot = true

func can_use_basic_attack() -> bool:
	return basic_attack_timer.is_stopped()

func use_basic_attack(attack: AttackBase, usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> void:
	if not can_use_basic_attack(): return
	if attack.atacar(usuario, alvo):
		usuario.anim_ataque()   # 0,2 s no frame de ataque
		basic_attack_timer.start(attack.cooldown)

func can_use_skill() -> bool:
	return skill_timer.is_stopped() and not _castando

func use_skill(skill: SkillBase, usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> void:
	if not can_use_skill(): return
	_castando = true
	usuario.anim_cast_inicio()
	var usou: bool = await skill.executar(usuario, alvo)   # espera o cast, se houver
	_castando = false
	if not is_instance_valid(usuario):
		return
	if usou:
		usuario.anim_cast_fim()   # cast + 0,2 s
		skill_timer.start(skill.cooldown)
	else:
		usuario.anim_cast_cancelar()   # falhou: não mostra animação

func todos_em_cooldown() -> bool:
	return not can_use_basic_attack() and not can_use_skill()
