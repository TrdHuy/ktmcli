shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D filtered : filter_linear, repeat_disable;

void fragment() {
	// The linear-capable shader variant thresholds after filtering. MainGame
	// has a hard knee, white bloom, no vignette, LUT or image filtering.
	vec3 source = sqrt(texture(TEXTURE, UV).rgb);
	vec3 light = sqrt(texture(filtered, UV).rgb);
	float peak = max(light.r, max(light.g, light.b));
	vec3 halo = light * (0.3 * max(peak - 0.5, 0.0) / max(peak, 0.00001));
	vec3 result = source + halo * halo;
	COLOR = vec4(result * result, 1.0);
}
