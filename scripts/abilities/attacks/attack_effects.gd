class_name AttackEffects
extends RefCounted

static func spawn(effect_scene: PackedScene, parent: Node, world_position: Vector2, rotation: float = 0.0) -> Node2D:
	if effect_scene == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var effect := effect_scene.instantiate() as Node2D
	if effect == null:
		push_warning("A cena de efeito do ataque precisa ter um Node2D como raiz.")
		return null
	parent.add_child(effect)
	effect.global_position = world_position
	effect.global_rotation = rotation

	var particle_nodes := effect.find_children("*", "GPUParticles2D", true, false)
	particle_nodes.append_array(effect.find_children("*", "CPUParticles2D", true, false))
	if particle_nodes.is_empty():
		push_warning("A cena de efeito não contém GPUParticles2D nem CPUParticles2D.")
		_cleanup_after(effect, 1.25)
		return effect

	var cleanup_time := 0.25
	for particle_node in particle_nodes:
		var lifetime := 1.0
		if particle_node is GPUParticles2D:
			var gpu := particle_node as GPUParticles2D
			lifetime = gpu.lifetime
			gpu.restart()
			gpu.emitting = true
		elif particle_node is CPUParticles2D:
			var cpu := particle_node as CPUParticles2D
			lifetime = cpu.lifetime
			cpu.restart()
			cpu.emitting = true
		cleanup_time = maxf(cleanup_time, lifetime + 0.2)
	_cleanup_after(effect, cleanup_time)
	return effect

static func play_sound(sound: AudioStream, parent: Node, world_position: Vector2, volume_db: float = -7.0) -> AudioStreamPlayer2D:
	if sound == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null
	var player := AudioStreamPlayer2D.new()
	player.stream = sound
	player.volume_db = volume_db
	player.max_distance = 1100.0
	parent.add_child(player)
	player.global_position = world_position
	player.finished.connect(player.queue_free, CONNECT_ONE_SHOT)
	player.play()
	return player

static func _cleanup_after(effect: Node, delay: float) -> void:
	var timer := effect.get_tree().create_timer(delay)
	timer.timeout.connect(Callable(effect, "queue_free"), CONNECT_ONE_SHOT)
