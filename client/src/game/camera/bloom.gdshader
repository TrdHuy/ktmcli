shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D filtered : filter_linear, repeat_disable;

void fragment() {
	// Gamma-space scene with a hard knee and white bloom.
	vec3 source = texture(TEXTURE, UV).rgb;
	vec3 light = texture(filtered, UV).rgb;
	float peak = max(light.r, max(light.g, light.b));
	vec3 halo = light * (0.3 * max(peak - 0.5, 0.0) / max(peak, 0.00001));
	COLOR = vec4(source + halo, 1.0);
}
