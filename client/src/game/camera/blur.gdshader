shader_type canvas_item;
render_mode unshaded, blend_disabled;

// MainGame uses diffusion 0.6. The fractional last pass sets a 0.7 texel radius.
void fragment() {
	vec2 step_uv = TEXTURE_PIXEL_SIZE * 0.7;
	vec2 opposite = vec2(step_uv.x, -step_uv.y);
	vec3 total = texture(TEXTURE, UV - step_uv).rgb + texture(TEXTURE, UV + step_uv).rgb;
	total += texture(TEXTURE, UV - opposite).rgb + texture(TEXTURE, UV + opposite).rgb;
	COLOR = vec4(total * 0.25, 1.0);
}
