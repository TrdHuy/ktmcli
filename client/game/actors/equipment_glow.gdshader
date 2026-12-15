shader_type canvas_item;
render_mode blend_premul_alpha;

// Only the equipment layers carry a nonzero emission coefficient.
varying vec3 emission;
void vertex() {
	emission = INSTANCE_CUSTOM.rgb;
}
void fragment() {
	// Premultiply before the framebuffer clamps the brightened channel.
	// Ordinary draws with no per-instance glow still use normal source opacity.
	float a = COLOR.a;
	COLOR.rgb *= a * (vec3(1.0) + emission * a * a);
}
