extends ProjectileAttackBase
class_name RapidBurstAttack

@export_range(2, 12, 1) var projectile_count: int = 4
@export_range(0.01, 1.0, 0.01) var interval: float = 0.12

func atacar(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> bool:
	if not alvo_no_alcance(usuario, alvo):
		return false
	var emitter := Node.new()
	emitter.set_script(load("res://scripts/abilities/attacks/rapid_burst_emitter.gd"))
	usuario.get_parent().add_child(emitter)
	emitter.configure(self, usuario, alvo)
	return true
