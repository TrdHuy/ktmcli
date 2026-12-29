shader_type canvas_item;
render_mode blend_premul_alpha;

// INSTANCE_CUSTOM.a says what the draw is. Up to 1: equipment, rgb is its emission coefficient; zero for ordinary draws.
// SWAY (props.gd): a prop of the map, rgb is its index, the distance from the top edge to its foot, and the hinge row or -1.
const float SWAY = 1.5;
// Seconds, wrapped by props.gd on a whole period of every wave below.
uniform float wind_time;
varying flat vec4 custom;
varying flat vec4 shade;

// How far the picture moves at p, in pixels from its top left corner.
vec2 sway(vec2 p, vec2 size, float foot, float phase, float hinge, float t) {
	if (hinge >= 0.0) {
		// A flag flies from the hinge down.
		float k = clamp((p.y - hinge) / (size.y - hinge), 0.0, 1.0);
		return vec2(sin(t * 1.7 + phase - k * 2.4) * 3.4 + sin(t * 3.7 + phase - k * 4.0), sin(t * 2.3 + phase + p.x * 0.12) * 0.7)
			* k * (0.7 + 0.3 * sin(t * 0.5 + phase));
	}
	// The trunk stands still, the crown leans, and clumps of leaves tremble a little more.
	float h = clamp((foot - p.y) / foot, 0.0, 1.0);
	float wind = 0.6 + 0.4 * sin(t * 0.5 + phase * 0.7);
	float lean = (sin(t * 1.25 + phase) * 3.2 + sin(t * 2.9 + phase * 1.7) * 0.9 + 2.0 * wind) * wind * pow(max(h - 0.24, 0.0) / 0.76, 1.4);
	vec2 leaves = vec2(sin(t * 3.1 + p.x * 0.045 + p.y * 0.03 + phase), 0.8 * cos(t * 2.6 + p.x * 0.035 - p.y * 0.05 + phase));
	return vec2(lean, abs(lean) * 0.10) + leaves * smoothstep(0.34, 0.6, h) * wind * 0.9;
}

void vertex() {
	custom = INSTANCE_CUSTOM;
	shade = COLOR;
}

void fragment() {
	vec3 emission = custom.rgb;
	if (custom.a > SWAY) {
		vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
		vec2 p = UV * size;
		COLOR = texture(TEXTURE, (p - sway(p, size, custom.y, custom.x * 2.4, custom.z, wind_time)) / size) * shade;
		emission = vec3(0.0);
	}
	// Premultiply before the framebuffer clamps the brightened channel.
	// Ordinary draws with no per-instance glow still use normal source opacity.
	float a = COLOR.a;
	COLOR.rgb *= a * (vec3(1.0) + emission * a * a);
}
