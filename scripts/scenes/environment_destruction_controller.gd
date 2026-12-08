class_name EnvironmentDestructionController
extends Node

const ATTACK_EFFECTS := preload("res://scripts/abilities/attacks/attack_effects.gd")
const OBJECT_SPRITE_FRAGMENT_SCRIPT := preload("res://scripts/scenes/object_sprite_fragment.gd")
const BREAK_EFFECT: PackedScene = preload("res://scenes/particle_scenes/explosao_2.tscn")

@export_range(1.0, 5000.0, 1.0) var object_durability := 1.0
@export_range(1.0, 10000.0, 1.0) var wall_durability := 60.0

var _cell_health: Dictionary = {}
var _baking_regions: Dictionary = {}
var _rebake_requested: Dictionary = {}
var _navigation_backups: Dictionary = {}
var _navigation_region_refs: Dictionary = {}

func _ready() -> void:
	add_to_group("environment_destruction_controllers")

## Recebe impactos de ataques e de criaturas empurradas contra o cenario.
## O collider de TileMapLayer e tratado por celula para nao apagar a camada inteira.
func apply_impact(obstacle: Object, collider_rid: RID, damage: int, hit_position: Vector2 = Vector2.INF) -> bool:
	if obstacle == null or not is_instance_valid(obstacle):
		return false
	# Barreiras invisiveis da arena sao inquebraveis (e nao devem quebrar tiles vizinhos).
	if obstacle is Node and (obstacle as Node).is_in_group("barreira_inquebravel"):
		return false
	var amount := float(maxi(damage, 1))
	if obstacle is TileMapLayer:
		return _impact_tile(obstacle as TileMapLayer, collider_rid, amount, hit_position)
	if obstacle is TileMap:
		var tile_map := obstacle as TileMap
		var layer_index := tile_map.get_layer_for_body_rid(collider_rid)
		return _impact_legacy_tilemap(tile_map, layer_index, amount, hit_position)
	var resolved_hit := hit_position if hit_position != Vector2.INF else (obstacle as Node2D).global_position if obstacle is Node2D else Vector2.ZERO
	var nearby_layer := _find_nearby_collision_layer(resolved_hit)
	if nearby_layer != null:
		return _impact_tile(nearby_layer, RID(), amount, resolved_hit)
	if obstacle is Node2D:
		var node := obstacle as Node2D
		if not node.is_in_group("destructible_environment") and not bool(node.get_meta("destructible", false)):
			return false
		_destroy_node(node, hit_position if hit_position != Vector2.INF else node.global_position)
		return true
	return false

func _impact_legacy_tilemap(tile_map: TileMap, preferred_layer: int, damage: float, hit_position: Vector2) -> bool:
	if tile_map.tile_set == null:
		return false
	var world_hit := tile_map.global_position if hit_position == Vector2.INF else hit_position
	var contact_cell := tile_map.local_to_map(tile_map.to_local(world_hit))
	var cell := Vector2i.ZERO
	var selected_layer := -1
	var selected_source := -1
	var nearest_distance: float = INF
	var physics_layers := tile_map.tile_set.get_physics_layers_count()
	var first_layer := preferred_layer if preferred_layer >= 0 else 0
	var last_layer := preferred_layer + 1 if preferred_layer >= 0 else tile_map.get_layers_count()
	for layer_index in range(first_layer, last_layer):
		for y in range(contact_cell.y - 1, contact_cell.y + 2):
			for x in range(contact_cell.x - 1, contact_cell.x + 2):
				var candidate := Vector2i(x, y)
				var source_id := tile_map.get_cell_source_id(layer_index, candidate)
				if source_id < 0:
					continue
				var data := tile_map.get_cell_tile_data(layer_index, candidate)
				if data == null or not _tile_has_collision(data, physics_layers):
					continue
				var distance: float = tile_map.to_global(tile_map.map_to_local(candidate)).distance_squared_to(world_hit)
				if distance < nearest_distance:
					cell = candidate
					selected_layer = layer_index
					selected_source = source_id
					nearest_distance = distance
	if selected_layer < 0:
		return false
	var data := tile_map.get_cell_tile_data(selected_layer, cell)
	var atlas_coords := tile_map.get_cell_atlas_coords(selected_layer, cell)
	var alternative := tile_map.get_cell_alternative_tile(selected_layer, cell)
	var key := "%s:%d:%d:%d:%d:%d:%d" % [str(tile_map.get_instance_id()), selected_layer, cell.x, cell.y, selected_source, atlas_coords.x, atlas_coords.y + alternative]
	if not _cell_health.has(key):
		_cell_health[key] = _durability_for_tile(tile_map.tile_set, data)
	_cell_health[key] = float(_cell_health[key]) - damage
	if float(_cell_health[key]) > 0.0:
		return false
	_cell_health.erase(key)
	var destroyed_at := tile_map.to_global(tile_map.map_to_local(cell))
	_spawn_tile_fragments(tile_map.tile_set, selected_source, tile_map.get_cell_atlas_coords(selected_layer, cell), destroyed_at, tile_map.global_scale, tile_map.global_rotation)
	tile_map.erase_cell(selected_layer, cell)
	tile_map.force_update(selected_layer)
	ATTACK_EFFECTS.spawn(BREAK_EFFECT, get_parent(), destroyed_at)
	_request_navigation_rebake(tile_map)
	return true

func _impact_tile(layer: TileMapLayer, collider_rid: RID, damage: float, hit_position: Vector2) -> bool:
	if not is_instance_valid(layer) or layer.tile_set == null:
		return false
	var world_hit := layer.global_position if hit_position == Vector2.INF else hit_position
	var contact_cell := layer.local_to_map(layer.to_local(world_hit))
	if collider_rid.is_valid():
		var physics_cell := layer.get_coords_for_body_rid(collider_rid)
		if layer.get_cell_source_id(physics_cell) >= 0 and physics_cell.distance_to(contact_cell) <= 2.0:
			contact_cell = physics_cell
	var cell := Vector2i.ZERO
	var source_id := -1
	var nearest_distance: float = INF
	var physics_layers := layer.tile_set.get_physics_layers_count()
	# A posicao de contato pode cair em uma celula ocupada sem colisao, especialmente
	# quando arte e colisao estao em TileMapLayers diferentes. Procura a celula fisica real.
	for y in range(contact_cell.y - 1, contact_cell.y + 2):
		for x in range(contact_cell.x - 1, contact_cell.x + 2):
			var candidate := Vector2i(x, y)
			var candidate_source := layer.get_cell_source_id(candidate)
			if candidate_source < 0:
				continue
			var candidate_data := layer.get_cell_tile_data(candidate)
			if candidate_data == null or not _tile_has_collision(candidate_data, physics_layers):
				continue
			var candidate_distance: float = layer.to_global(layer.map_to_local(candidate)).distance_squared_to(world_hit)
			if candidate_distance < nearest_distance:
				cell = candidate
				source_id = candidate_source
				nearest_distance = candidate_distance
	if source_id < 0:
		return false
	var atlas_coords := layer.get_cell_atlas_coords(cell)
	var alternative := layer.get_cell_alternative_tile(cell)
	var tile_data := layer.get_cell_tile_data(cell)
	if tile_data == null:
		return false
	var cell_key := "%s:%d:%d:%d:%d:%d:%d" % [str(layer.get_instance_id()), cell.x, cell.y, source_id, atlas_coords.x, atlas_coords.y, alternative]
	if not _cell_health.has(cell_key):
		_cell_health[cell_key] = _durability_for_tile(layer.tile_set, tile_data)
	_cell_health[cell_key] = float(_cell_health[cell_key]) - damage
	if float(_cell_health[cell_key]) > 0.0:
		return false
	_cell_health.erase(cell_key)
	var destroyed_at := layer.to_global(layer.map_to_local(cell))
	_spawn_tile_fragments(layer.tile_set, source_id, atlas_coords, destroyed_at, layer.global_scale, layer.global_rotation)
	layer.erase_cell(cell)
	layer.update_internals()
	_remover_tiles_visuais_sobrepostos(layer, cell, source_id, atlas_coords)
	ATTACK_EFFECTS.spawn(BREAK_EFFECT, get_parent(), destroyed_at)
	_request_navigation_rebake(layer)
	return true

## Alguns objetos do tileset sao compostos por uma celula com colisao e outra
## celula apenas visual (por exemplo, o rosto sobre o tronco da arvore). Ao
## destruir a celula fisica, remove tambem as celulas visuais sobrepostas que
## usam a mesma textura, para a composicao inteira desaparecer de uma vez.
func _remover_tiles_visuais_sobrepostos(camada_origem: TileMapLayer, celula_origem: Vector2i, source_id: int, atlas_coords: Vector2i) -> void:
	var mapa := camada_origem.get_parent() as TileMap
	if mapa == null or camada_origem.tile_set == null:
		return
	var atlas_origem := camada_origem.tile_set.get_source(source_id) as TileSetAtlasSource
	if atlas_origem == null or atlas_origem.texture == null:
		return
	var tamanho_origem := atlas_origem.get_tile_size_in_atlas(atlas_coords)
	var tamanho_celula := Vector2(camada_origem.tile_set.tile_size) * camada_origem.global_scale.abs()
	var centro_origem := camada_origem.to_global(camada_origem.map_to_local(celula_origem))
	var extensao_origem := tamanho_celula * Vector2(tamanho_origem)
	# Os tiles auxiliares podem estar deslocados em relacao a celula de colisao.
	# A busca usa uma distancia baseada no tamanho do sprite, incluindo tiles
	# auxiliares com colisao propria.
	var raio_busca := maxf(extensao_origem.length() * 0.6, tamanho_celula.length() * 2.0)

	for node in mapa.find_children("*", "TileMapLayer", true, false):
		var camada := node as TileMapLayer
		if camada.tile_set == null:
			continue
		for celula in camada.get_used_cells():
			var id_fonte := camada.get_cell_source_id(celula)
			var atlas_camada := camada.tile_set.get_source(id_fonte) as TileSetAtlasSource
			if atlas_camada == null or atlas_camada.texture != atlas_origem.texture:
				continue
			var centro_celula := camada.to_global(camada.map_to_local(celula))
			if centro_origem.distance_to(centro_celula) > raio_busca:
				continue
			var coords_atlas := camada.get_cell_atlas_coords(celula)
			var posicao_fragmento := centro_celula
			_spawn_tile_fragments(camada.tile_set, id_fonte, coords_atlas, posicao_fragmento, camada.global_scale, camada.global_rotation)
			camada.erase_cell(celula)
			camada.update_internals()

func _spawn_tile_fragments(tile_set: TileSet, source_id: int, atlas_coords: Vector2i, world_position: Vector2, world_scale: Vector2, world_rotation: float) -> void:
	var source := tile_set.get_source(source_id) as TileSetAtlasSource
	if source == null or source.get_runtime_texture() == null:
		return
	var texture_region := source.get_runtime_tile_texture_region(atlas_coords, 0)
	_spawn_texture_fragments(source.get_runtime_texture(), Rect2(texture_region.position, texture_region.size), world_position, world_scale, world_rotation)

func _spawn_texture_fragments(texture: Texture2D, region: Rect2, world_position: Vector2, world_scale: Vector2, world_rotation: float) -> void:
	if texture == null or region.size.x < 5.0 or region.size.y < 2.0:
		return
	var fragment_size := Vector2(region.size.x / 5.0, region.size.y / 2.0)
	for row in range(2):
		for column in range(5):
			var part_region := Rect2(region.position + Vector2(column * fragment_size.x, row * fragment_size.y), fragment_size)
			var local_offset := Vector2((column + 0.5) * fragment_size.x - region.size.x * 0.5, (row + 0.5) * fragment_size.y - region.size.y * 0.5)
			var launch_position := world_position + (local_offset * world_scale).rotated(world_rotation)
			var horizontal := (float(column) - 2.0) * 32.0 + randf_range(-28.0, 28.0)
			var initial_velocity := Vector2(horizontal, randf_range(-150.0, -75.0)).rotated(world_rotation)
			var fragment := Sprite2D.new()
			fragment.set_script(OBJECT_SPRITE_FRAGMENT_SCRIPT)
			get_parent().add_child(fragment)
			fragment.call("configure", texture, part_region, launch_position, initial_velocity, world_scale, world_rotation, randf_range(-8.0, 8.0), randf_range(0.72, 1.05))

func _find_nearby_collision_layer(world_position: Vector2) -> TileMapLayer:
	var search_root := get_parent()
	if search_root == null:
		return null
	var best_layer: TileMapLayer
	var best_distance: float = INF
	for node in search_root.find_children("*", "TileMapLayer", true, false):
		var layer := node as TileMapLayer
		if layer.tile_set == null:
			continue
		var center_cell := layer.local_to_map(layer.to_local(world_position))
		for y in range(center_cell.y - 1, center_cell.y + 2):
			for x in range(center_cell.x - 1, center_cell.x + 2):
				var cell := Vector2i(x, y)
				var tile_data := layer.get_cell_tile_data(cell)
				if tile_data == null or not _tile_has_collision(tile_data, layer.tile_set.get_physics_layers_count()):
					continue
				var distance: float = layer.to_global(layer.map_to_local(cell)).distance_squared_to(world_position)
				if distance < best_distance:
					best_layer = layer
					best_distance = distance
	return best_layer

func _tile_has_collision(tile_data: TileData, physics_layer_count: int) -> bool:
	for physics_layer in physics_layer_count:
		if tile_data.get_collision_polygons_count(physics_layer) > 0:
			return true
	return false

func _durability_for_tile(tile_set: TileSet, tile_data: TileData) -> float:
	# A durabilidade depende da geometria da colisao, nunca do nome da arena/camada.
	var max_area := 0.0
	for physics_layer in tile_set.get_physics_layers_count():
		for polygon_index in tile_data.get_collision_polygons_count(physics_layer):
			var polygon := tile_data.get_collision_polygon_points(physics_layer, polygon_index)
			max_area = maxf(max_area, _polygon_area(polygon))
	return wall_durability if max_area >= 900.0 else object_durability

func _polygon_area(points: PackedVector2Array) -> float:
	if points.size() < 3:
		return 0.0
	var area := 0.0
	for index in points.size():
		var next_index := (index + 1) % points.size()
		area += points[index].x * points[next_index].y - points[next_index].x * points[index].y
	return absf(area) * 0.5

func _destroy_node(node: Node2D, effect_position: Vector2) -> void:
	ATTACK_EFFECTS.spawn(BREAK_EFFECT, get_parent(), effect_position)
	_spawn_node_fragments(node)
	_set_collision_enabled(node, false)
	node.visible = false
	_request_navigation_rebake(node)
	var timer := get_tree().create_timer(0.15)
	timer.timeout.connect(Callable(node, "queue_free"), CONNECT_ONE_SHOT)

func _spawn_node_fragments(node: Node2D) -> void:
	var sprites: Array[Sprite2D] = []
	if node is Sprite2D:
		sprites.append(node as Sprite2D)
	for child in node.find_children("*", "Sprite2D", true, false):
		sprites.append(child as Sprite2D)
	for sprite in sprites:
		if sprite.texture == null or not sprite.visible:
			continue
		var region := Rect2(Vector2.ZERO, sprite.texture.get_size())
		if sprite.hframes > 1 or sprite.vframes > 1:
			var frame_size := sprite.texture.get_size() / Vector2(sprite.hframes, sprite.vframes)
			region = Rect2(frame_size * Vector2(sprite.frame_coords), frame_size)
		elif sprite.region_enabled:
			region = sprite.region_rect
		var center_local := sprite.offset if sprite.centered else sprite.offset + region.size * 0.5
		var center_world: Vector2 = sprite.global_transform * center_local
		_spawn_texture_fragments(sprite.texture, region, center_world, sprite.global_scale, sprite.global_rotation)
	var animated_sprites: Array[AnimatedSprite2D] = []
	if node is AnimatedSprite2D:
		animated_sprites.append(node as AnimatedSprite2D)
	for child in node.find_children("*", "AnimatedSprite2D", true, false):
		animated_sprites.append(child as AnimatedSprite2D)
	for child in animated_sprites:
		var animated := child
		if animated.sprite_frames == null or not animated.visible:
			continue
		var texture := animated.sprite_frames.get_frame_texture(animated.animation, animated.frame)
		if texture != null:
			var center_world: Vector2 = animated.global_transform * animated.offset
			_spawn_texture_fragments(texture, Rect2(Vector2.ZERO, texture.get_size()), center_world, animated.global_scale, animated.global_rotation)

func fragmentar_criatura(criatura: Node2D) -> void:
	if criatura == null or not is_instance_valid(criatura):
		return
	_spawn_node_fragments(criatura)
	for animated in criatura.find_children("*", "AnimatedSprite2D", true, false):
		(animated as AnimatedSprite2D).hide()

func _set_collision_enabled(parent: Node, enabled: bool) -> void:
	for child in parent.get_children():
		if child is CollisionShape2D or child is CollisionPolygon2D:
			child.set_deferred("disabled", not enabled)
		_set_collision_enabled(child, enabled)

func _request_navigation_rebake(source: Node) -> void:
	var search_root := get_parent()
	if search_root == null:
		return
	var region: NavigationRegion2D
	var menor_distancia: float = INF
	var origem := (source as Node2D).global_position if source is Node2D else Vector2.ZERO
	for node in search_root.find_children("*", "NavigationRegion2D", true, false):
		var candidate := node as NavigationRegion2D
		var distancia: float = origem.distance_squared_to(candidate.global_position)
		if distancia < menor_distancia:
			region = candidate
			menor_distancia = distancia
	if region == null:
		return
	var region_id := region.get_instance_id()
	_navigation_region_refs[region_id] = region
	_rebake_requested[region_id] = region
	if _baking_regions.has(region_id):
		return
	_start_navigation_rebake(region, region_id)

func _start_navigation_rebake(region: NavigationRegion2D, region_id: int) -> void:
	if not is_instance_valid(region) or not _rebake_requested.has(region_id):
		return
	_rebake_requested.erase(region_id)
	if region.navigation_polygon == null:
		return
	_navigation_backups[region_id] = region.navigation_polygon.duplicate(true)
	_baking_regions[region_id] = true
	if not region.bake_finished.is_connected(_on_navigation_bake_finished):
		region.bake_finished.connect(_on_navigation_bake_finished.bind(region_id), CONNECT_ONE_SHOT)
	region.bake_navigation_polygon(true)

func _on_navigation_bake_finished(region_id: int) -> void:
	var region := _find_navigation_region(region_id)
	if is_instance_valid(region) and region.navigation_polygon != null and region.navigation_polygon.get_polygon_count() == 0:
		region.navigation_polygon = _navigation_backups.get(region_id) as NavigationPolygon
		_rebake_requested.erase(region_id)
		push_warning("O bake do mapa nao encontrou geometria navegavel; a navegacao anterior foi preservada.")
	_navigation_backups.erase(region_id)
	# O bake termina antes do NavigationServer sincronizar a nova geometria do mapa.
	await get_tree().physics_frame
	_baking_regions.erase(region_id)
	if _rebake_requested.has(region_id):
		var queued_region := _rebake_requested[region_id] as NavigationRegion2D
		_start_navigation_rebake(queued_region, region_id)

func _find_navigation_region(region_id: int) -> NavigationRegion2D:
	return _navigation_region_refs.get(region_id) as NavigationRegion2D
