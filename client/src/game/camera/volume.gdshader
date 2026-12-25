shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D detail : filter_linear, repeat_disable;
uniform float radius = 1.0;
uniform float gain = 0.0;
uniform float threshold = 0.0;
uniform float knee = 1.0;
uniform float weight = 0.0;
uniform bool mobile_gamma = false;

vec3 composite(vec3 image, vec3 light) {
	if (mobile_gamma) {
		return sqrt(image * image + light);
	}
	vec3 linear = mix(image / 12.92, pow((image + 0.055) / 1.055, vec3(2.4)),
		greaterThan(image, vec3(0.04045))) + light;
	return mix(linear * 12.92, pow(linear, vec3(1.0 / 2.4)) * 1.055 - 0.055,
		greaterThan(linear, vec3(0.0031308)));
}

void fragment() {
	vec2 d = TEXTURE_PIXEL_SIZE * radius;
	vec2 e = vec2(d.x, -d.y);
	vec3 box = (texture(TEXTURE,UV+d).rgb + texture(TEXTURE,UV-d).rgb
		+ texture(TEXTURE,UV+e).rgb + texture(TEXTURE,UV-e).rgb) * 0.25;
	if (threshold > 0.0) {
		float peak = max(box.r, max(box.g, box.b));
		float delta = peak - threshold;
		float transition = clamp(delta + knee, 0.0, 2.0 * knee);
		box *= max(transition * transition / (4.0 * knee), delta) / max(peak, 0.00001);
	} else if (weight > 0.0) {
		box = mix(box, texture(detail,UV).rgb, weight);
	} else if (gain > 0.0) {
		box = composite(texture(detail,UV).rgb, gain * box);
	}
	COLOR = vec4(box,1.0);
}
