shader_type canvas_item;

uniform vec2 screen_size = vec2(640.0, 360.0);
uniform vec2 focus_center = vec2(320.0, 180.0);
uniform vec2 focus_half_size = vec2(30.0, 30.0);
uniform float corner_radius = 18.0;
uniform float edge_softness = 1.5;
uniform float dim_alpha = 0.68;
uniform bool focus_circle = false;

void fragment() {
	vec2 pixel_position = UV * screen_size;
    float outside_distance;
    if (focus_circle) {
        outside_distance = length(pixel_position - focus_center) - max(focus_half_size.x, focus_half_size.y);
    } else {
        vec2 local_position = abs(pixel_position - focus_center) - focus_half_size + vec2(corner_radius);
        outside_distance = length(max(local_position, vec2(0.0))) + min(max(local_position.x, local_position.y), 0.0) - corner_radius;
    }
	float darkness = smoothstep(-edge_softness, edge_softness, outside_distance);
	COLOR = vec4(0.0, 0.0, 0.0, dim_alpha * darkness);
}
