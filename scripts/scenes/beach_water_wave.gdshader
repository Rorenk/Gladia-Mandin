shader_type canvas_item;

uniform float wave_amplitude = 1.5;
uniform float wave_frequency = 0.035;
uniform float wave_speed = 1.8;

void vertex() {
	VERTEX.y += sin((VERTEX.x + TIME * wave_speed) * wave_frequency) * wave_amplitude;
}
