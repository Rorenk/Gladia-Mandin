extends Sprite2D

var velocity: Vector2 = Vector2.ZERO
var gravity: float = 420.0
var spin_speed: float = 0.0
var lifetime: float = 0.85
var elapsed: float = 0.0
var initial_alpha: float = 1.0

func configure(source_texture: Texture2D, source_region: Rect2, start: Vector2, initial_velocity: Vector2, scale_global: Vector2, rotation_global: float, spin: float, duration: float) -> void:
	texture = source_texture
	region_enabled = true
	region_filter_clip_enabled = true
	region_rect = source_region
	global_position = start
	global_scale = scale_global
	global_rotation = rotation_global
	velocity = initial_velocity
	spin_speed = spin
	lifetime = maxf(duration, 0.1)
	initial_alpha = modulate.a

func _process(delta: float) -> void:
	elapsed += delta
	velocity.y += gravity * delta
	global_position += velocity * delta
	global_rotation += spin_speed * delta
	var fade_start := lifetime * 0.48
	if elapsed >= fade_start:
		modulate.a = initial_alpha * (1.0 - clampf((elapsed - fade_start) / maxf(lifetime - fade_start, 0.001), 0.0, 1.0))
	if elapsed >= lifetime:
		queue_free()
