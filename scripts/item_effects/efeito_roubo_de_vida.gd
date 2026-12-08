class_name EfeitoRouboDeVida
extends ItemEffect
## Cura o portador em uma fração do dano que ele realmente causou (0.2 = 20%).

@export_range(0.0, 1.0, 0.01) var percentual: float = 0.20

func ao_causar_dano(ctx: HitContext, dano_aplicado: int) -> void:
	if dano_aplicado <= 0 or not is_instance_valid(ctx.atacante):
		return
	var dados := ctx.atacante.creature_dados
	if dados == null or dados.creature_current_hp <= 0:
		return   # quem já caiu não é revivido
	var cura := roundi(float(dano_aplicado) * percentual)
	if cura > 0:
		dados.curar(cura)
