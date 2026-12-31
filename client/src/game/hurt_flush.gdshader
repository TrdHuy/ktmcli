shader_type canvas_item;
render_mode blend_add;
// Quầng đỏ cam quanh thân lúc vừa trúng đòn (KiemTheMobile#430).
uniform float power = 0.0;

void fragment() {
	vec2 p = UV*2.0-1.0;
	COLOR = vec4(vec3(0.15,0.045,0.018)*pow(max(0.0,1.0-length(p)),1.4)*power,1.0);
}
