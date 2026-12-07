extends AttackBase
class_name LandMineAttack

@export var damage: int = 45
@export var attack_range: float = 190.0
@export_range(1, 6, 1) var mine_count: int = 2
@export var path_ahead_distance: float = 96.0
@export var placement_spread: float = 38.0
@export_range(1, 32, 1) var placement_attempts: int = 16
@export var arm_delay: float = 0.45
@export var mine_lifetime: float = 8.0
@export var trigger_radius: float = 12.0
@export var explosion_radius: float = 52.0
@export var knockback_force: float = 160.0
@export var knockback_duration: float = 0.15

const MINE_SCENE_PATH := "res://scenes/attack_mine.tscn"
const ATTACK_EFFECTS := preload("res://scripts/abilities/attacks/attack_effects.gd")

func atacar(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate) -> bool:
	if not is_instance_valid(usuario) or not is_instance_valid(alvo) or alvo.creature_dados == null:
		return false
	if alvo.creature_dados.creature_current_hp <= 0 or usuario.global_position.distance_to(alvo.global_position) > attack_range:
		return false
	var mine_scene := load(MINE_SCENE_PATH) as PackedScene
	if mine_scene == null:
		push_error("Não foi possível carregar a cena da mina: " + MINE_SCENE_PATH)
		return false
	var parent := usuario.get_parent()
	if parent == null:
		return false

	var placements: Array[Vector2] = []
	for _mine_index in mine_count:
		var position := _choose_mine_position(usuario, alvo, placements)
		if position == Vector2.INF:
			continue
		var mine := mine_scene.instantiate() as AttackMine
		if mine == null:
			continue
		mine.configure(self, usuario)
		parent.add_child(mine)
		mine.global_position = position
		mine.armar()
		ATTACK_EFFECTS.spawn(attack_particle, parent, position)
		placements.append(position)
	return not placements.is_empty()

func _choose_mine_position(usuario: CreatureBattleTemplate, alvo: CreatureBattleTemplate, previous: Array[Vector2]) -> Vector2:
	var nav_map := usuario.nav_agent.get_navigation_map() if usuario.nav_agent != null else RID()
	var has_navigation := nav_map.is_valid() and not NavigationServer2D.map_get_regions(nav_map).is_empty()
	var route := PackedVector2Array()
	if has_navigation:
		route = NavigationServer2D.map_get_path(nav_map, alvo.global_position, usuario.global_position, true)
	if route.size() < 2:
		route = PackedVector2Array([alvo.global_position, usuario.global_position])

	var route_length := _path_length(route)
	if route_length < 1.0:
		return Vector2.INF
	var max_advance := minf(path_ahead_distance, route_length * 0.82)
	var min_advance := minf(maxf(trigger_radius * 2.0 + 8.0, route_length * 0.2), max_advance * 0.9)
	var space := usuario.get_world_2d().direct_space_state
	for _attempt in placement_attempts:
		var advance := randf_range(min_advance, max_advance)
		var point := _point_on_path(route, advance)
		var direction := (usuario.global_position - alvo.global_position).normalized()
		if direction == Vector2.ZERO:
			direction = Vector2.RIGHT
		var lateral := direction.orthogonal() * randf_range(-placement_spread, placement_spread)
		var candidate: Vector2 = point + lateral
		if has_navigation:
			candidate = NavigationServer2D.map_get_closest_point(nav_map, candidate)
		if candidate.distance_to(usuario.global_position) < 28.0 or candidate.distance_to(alvo.global_position) > path_ahead_distance + placement_spread + 16.0:
			continue
		if candidate.distance_to(usuario.global_position) > attack_range:
			continue
		var overlaps_previous := false
		for prior in previous:
			if candidate.distance_to(prior) < trigger_radius * 2.0 + 14.0:
				overlaps_previous = true
				break
		if overlaps_previous or not _position_is_clear(space, candidate):
			continue
		if has_navigation:
			var path_to_caster := NavigationServer2D.map_get_path(nav_map, candidate, usuario.global_position, true)
			if path_to_caster.size() < 2:
				continue
		return candidate

	# Se o mapa não tiver navegação configurada, ainda posiciona a mina sobre
	# o caminho direto entre o alvo e a criatura, nunca dentro do próprio caster.
	var fallback := alvo.global_position.lerp(usuario.global_position, 0.45)
	if fallback.distance_to(usuario.global_position) <= attack_range and _position_is_clear(space, fallback):
		for prior in previous:
			if fallback.distance_to(prior) < trigger_radius * 2.0 + 14.0:
				return Vector2.INF
		return fallback
	return Vector2.INF

func _position_is_clear(space: PhysicsDirectSpaceState2D, candidate: Vector2) -> bool:
	var shape := CircleShape2D.new()
	shape.radius = maxf(trigger_radius * 0.65, 7.0)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, candidate)
	query.collision_mask = 1
	query.collide_with_bodies = true
	query.collide_with_areas = false
	return space.intersect_shape(query, 1).is_empty()

func _path_length(path: PackedVector2Array) -> float:
	var length := 0.0
	for index in range(1, path.size()):
		length += path[index - 1].distance_to(path[index])
	return length

func _point_on_path(path: PackedVector2Array, distance: float) -> Vector2:
	var remaining := distance
	for index in range(1, path.size()):
		var segment := path[index - 1].distance_to(path[index])
		if remaining <= segment:
			return path[index - 1].lerp(path[index], remaining / maxf(segment, 0.001))
		remaining -= segment
	return path[path.size() - 1]
