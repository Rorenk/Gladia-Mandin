class_name EfeitoUltimoSuspiro
extends ItemEffect

const ATTACK_EFFECTS := preload("res://scripts/abilities/attacks/attack_effects.gd")
const EXPLOSION_SCENE: PackedScene = preload("res://scenes/particle_scenes/explosao_2.tscn")

@export_range(0.0, 1.0, 0.01) var fracao_dano_vida_maxima: float = 0.25
@export_range(16.0, 400.0, 1.0) var raio_explosao: float = 112.0
var _explodiu := false

func ao_equipar(_criatura: CreatureBattleTemplate) -> void:
	_explodiu = false

func ao_morrer(criatura: CreatureBattleTemplate) -> void:
	if _explodiu or criatura.creature_dados == null:
		return
	_explodiu = true
	var raiz := criatura.get_parent()
	ATTACK_EFFECTS.spawn(EXPLOSION_SCENE, raiz, criatura.global_position)
	var controller := criatura.get_tree().get_first_node_in_group("environment_destruction_controllers")
	if controller != null and controller.has_method("fragmentar_criatura"):
		controller.call("fragmentar_criatura", criatura)
	else:
		criatura.sprite.hide()
	_causar_dano_em_area(criatura)

func _causar_dano_em_area(criatura: CreatureBattleTemplate) -> void:
	var shape := CircleShape2D.new()
	shape.radius = raio_explosao
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, criatura.global_position)
	query.collision_mask = criatura.inimigos_mask
	query.collide_with_bodies = true
	query.collide_with_areas = false
	query.exclude = [criatura.get_rid()]
	var dano := maxi(roundi(float(criatura.creature_dados.creature_max_hp) * fracao_dano_vida_maxima), 0)
	var atingidos: Array[CreatureBattleTemplate] = []
	for resultado in criatura.get_world_2d().direct_space_state.intersect_shape(query, 32):
		var alvo := resultado.get("collider") as CreatureBattleTemplate
		if alvo == null or alvo == criatura or alvo in atingidos or alvo.creature_dados == null or alvo.creature_dados.creature_current_hp <= 0:
			continue
		if (alvo.collision_layer & criatura.inimigos_mask) == 0:
			continue
		atingidos.append(alvo)
		criatura.aplicar_dano_de_ataque(alvo, null, dano, false)

func ao_encerrar_batalha(_criatura: CreatureBattleTemplate) -> void:
	_explodiu = false
