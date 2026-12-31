shader_type canvas_item;
render_mode blend_add;
// Đốm sáng hồi máu dâng từ chân lên đầu (KiemTheMobile#430). heal_ring.gd cho tâm và độ tản của hai luồng, mỗi đốm giữ chỗ riêng quanh tâm.
uniform float age = 1.0;
uniform vec2 right;
uniform vec2 right_spread;
uniform vec2 left;
uniform vec2 left_spread;
varying float shine;

void vertex() {
	float turn = COLOR.r*TAU+age*2.0;
	vec2 at = vec2(cos(turn),sin(turn))*sqrt(COLOR.g);
	vec2 spot = COLOR.a>0.5 ? right+at*right_spread : left+at*left_spread;
	float begin = 0.03+COLOR.b*0.18;
	shine = smoothstep(begin,begin+0.14,age)*(1.0-smoothstep(0.72,0.98,age));
	VERTEX = spot+UV*mix(9.0,15.0,smoothstep(0.1,0.5,age));
	COLOR = vec4(1.0);
}

void fragment() {
	float r = length(UV);
	float halo = pow(max(0.0,1.0-r),2.0);
	float core = 1.0-smoothstep(0.02,0.26,r);
	COLOR = vec4((vec3(0.15,0.24,0.18)*halo+vec3(0.17,0.2,0.17)*core)*shine,1.0);
}
