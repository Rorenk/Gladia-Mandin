extends Node

var attack: RapidBurstAttack
var caster: CreatureBattleTemplate
var target: CreatureBattleTemplate

func configure(attack_data: RapidBurstAttack, user: CreatureBattleTemplate, enemy: CreatureBattleTemplate) -> void:
	attack = attack_data
	caster = user
	target = enemy
	_run_burst()

func _run_burst() -> void:
	for i in attack.projectile_count:
		if not is_instance_valid(caster) or not is_instance_valid(target):
			break
		var direction := attack.direcao_para(caster, target)
		attack.criar_projetil(caster, target, direction)
		if i < attack.projectile_count - 1:
			await get_tree().create_timer(attack.interval).timeout
	queue_free()
