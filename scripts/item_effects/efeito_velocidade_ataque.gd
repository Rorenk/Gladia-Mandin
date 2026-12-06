class_name EfeitoVelocidadeAtaque
extends ItemEffect
## Aumenta a velocidade de ataque: reduz o cooldown do ataque básico.
## 0.10 = ataca 10% mais rápido.

@export_range(0.0, 2.0, 0.01) var percentual: float = 0.10

func modificar_cooldown(cooldown: float) -> float:
	return cooldown / (1.0 + percentual)
