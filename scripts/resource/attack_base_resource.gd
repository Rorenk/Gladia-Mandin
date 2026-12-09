class_name AttackBase
extends Resource

@export var hitbox_shape: Shape2D
@export var skill_name: String
@export var cooldown: float
@export var has_knockback: bool
@export var skill_description: String
@export var skill_icon: Texture2D
@export var attack_particle: PackedScene
@export var cast_sound: AudioStream
@export var fire_sound: AudioStream
@export var hitbox_duration: float = 0.15
@export var attack_texture: Texture2D
## Fração do ataque da criatura somada ao dano base (0.10 = 10%).
@export_range(0.0, 1.0, 0.01) var strength_scaling: float = 0.10
@export_range(0.0, 0.05, 0.001) var critical_chance_per_luck: float = 0.01
@export_range(0.0, 1.0, 0.01) var critical_chance_cap: float = 1.0
@export_range(1.0, 4.0, 0.05) var critical_damage_multiplier: float = 1.75
@export_range(1.0, 4.0, 0.05) var critical_knockback_multiplier: float = 3.0
## Knockback leve aplicado somente quando um critico vem de um ataque sem recuo.
@export_range(1.0, 120.0, 1.0) var critical_min_knockback_force: float = 45.0
@export_range(0.05, 0.5, 0.01) var critical_knockback_duration: float = 0.45

func calcular_dano(usuario: CreatureBattleTemplate, dano_base: int) -> int:
	if usuario == null or usuario.creature_dados == null:
		return maxi(dano_base, 0)
	var forca := maxi(usuario.creature_dados.creature_attack, 0)
	return maxi(roundi(float(dano_base) + float(forca) * strength_scaling), 0)

func calcular_impacto(usuario: CreatureBattleTemplate, dano_base: int, knockback_force: float = 0.0, knockback_duration: float = 0.0) -> Dictionary:
	var dano := calcular_dano(usuario, dano_base)
	var sorte := 0
	if usuario != null and usuario.creature_dados != null:
		sorte = maxi(usuario.creature_dados.creature_luck, 0)
	var chance_critico := clampf(float(sorte) * critical_chance_per_luck, 0.0, critical_chance_cap)
	var critico := randf() < chance_critico
	if critico:
		dano = roundi(float(dano) * critical_damage_multiplier)
		if knockback_force <= 0.0:
			knockback_force = critical_min_knockback_force
			knockback_duration = critical_knockback_duration
		knockback_force *= critical_knockback_multiplier
		if knockback_duration <= 0.0:
			knockback_duration = critical_knockback_duration
	return {
		"damage": dano,
		"knockback_force": knockback_force,
		"knockback_duration": knockback_duration,
		"critical": critico,
	}

func get_icon() -> Texture2D:
	return skill_icon if skill_icon != null else attack_texture

func get_description() -> String:
	return GameState.texto_sem_acentos(skill_description)

func get_attack_name() -> String:
	return GameState.texto_sem_acentos(skill_name)

func atacar(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> bool:
	return false


#func _spawn_attack_particle(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> void:
#	if attack_particle == null:
#		return
#	var efeito := attack_particle.instantiate()
#	usuario.get_parent().add_child(efeito)
#	efeito.global_position = usuario.global_position.lerp(alvo.global_position, 0.5)
