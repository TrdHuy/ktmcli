shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Uốn tranh nhân vật theo bản đồ chuyển động, vẽ mực loang lúc hiện ra và bóng dưới chân. Tọa độ p tính theo px của tranh gốc.
uniform sampler2D body : filter_linear, repeat_disable;
uniform sampler2D charm : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_disable;
uniform sampler2D body_one : filter_linear, repeat_disable;	// hệ số sóng 1 chu kỳ: cos x, sin x, cos y, sin y
uniform sampler2D body_two : filter_linear, repeat_disable;	// 2 chu kỳ
uniform sampler2D charm_one : filter_linear, repeat_disable;
uniform sampler2D charm_two : filter_linear, repeat_disable;
uniform vec4 frame_box;	// x, y, rộng, cao
uniform vec4 body_box;	// x0, y0, x1, y1
uniform vec4 charm_box;
uniform vec4 field_box;
uniform vec2 center;
uniform vec4 wave;	// cos, sin của 1 chu kỳ; cos, sin của 2 chu kỳ
uniform float progress = 1.0;	// tiến độ đoạn hiện ra, 1 là đoạn lặp
const vec3 INK = vec3(0.10,0.14,0.19);
varying vec2 p;
void vertex() { p = VERTEX; }
vec2 shift(sampler2D a, sampler2D b, vec2 v) {
	vec2 u = (v-field_box.xy)/(field_box.zw-field_box.xy);
	vec4 m = texture(a,u), n = texture(b,u);
	return vec2(dot(m.xy,wave.xy)+dot(n.xy,wave.zw), dot(m.zw,wave.xy)+dot(n.zw,wave.zw));
}
vec4 pick(sampler2D t, vec4 r, vec2 v) {
	vec2 u = (v-r.xy)/(r.zw-r.xy); vec4 c = texture(t,u);
	c.a *= step(0.0,u.x)*step(u.x,1.0)*step(0.0,u.y)*step(u.y,1.0);
	return vec4(c.rgb*c.a,c.a);
}
vec4 over(vec4 d, vec4 t) { return t+d*(1.0-t.a); }
float ease(float v) { return smoothstep(0.0,1.0,v); }
vec2 mirror(vec2 u) { return 1.0-abs(1.0-mod(u,2.0)); }
vec4 ink(float a) { return vec4(INK*a,a); }
void fragment() {
	vec2 u = shift(body_one,body_two,p); u = shift(body_one,body_two,p-u); u = shift(body_one,body_two,p-u);
	vec4 o = pick(body,body_box,p-u);
	vec2 v = shift(charm_one,charm_two,p); v = shift(charm_one,charm_two,p-v);
	o = over(o,pick(charm,charm_box,p-v));
	if (progress < 1.0) {
		vec2 c = p-frame_box.xy;
		vec2 n = texture(noise,c/frame_box.zw).rg;
		float rise = clamp((center.y-p.y)/1500.0,0.0,1.0);
		float shown = ease((progress*1.75-0.22-0.38*rise-0.75*(n.x-0.5)-0.2*(n.y-0.5))/0.22);
		float tint = ease((progress*1.75-0.62-0.38*rise-0.5*(n.x-0.5))/0.34);
		o = vec4(mix(o.a*INK+dot(o.rgb,vec3(0.3,0.59,0.11))*0.55,o.rgb,tint),o.a)*shown;
		float drift = progress*260.0;
		float cloud = texture(noise,mirror((c+vec2(40.0*sin(c.y/170.0+progress*5.0),drift))/frame_box.zw)).r*0.6
			+texture(noise,mirror((c+vec2(-50.0*sin(c.y/120.0+progress*4.0),drift*1.6))/frame_box.zw)).g*0.4;
		float front = (rise+0.3*(n.x-0.5)-(progress*1.15+0.05))/0.33;
		float smoke = ease((cloud-0.40)/0.33)*exp(-front*front)*exp(-pow(abs(p.x-center.x)/(215.0+130.0*sin(PI*progress)),3.0))
			*max(0.0,sin(PI*min(1.0,progress*1.05)))*0.8*(1.0-ease((p.y-1440.0)/90.0))*ease((p.y+100.0+50.0*(n.y-0.5))/190.0);
		o = over(over(ink(smoke)*0.8,o),ink(smoke*ease((n.y-0.45)/0.25)*0.55));
		float reach = length(vec2(p.x-center.x,(p.y-center.y)/0.17));
		float spread = 390.0*(1.0-pow(1.0-progress,2.2))+1.0;
		o = over(ink(ease((spread+70.0*(n.x-0.5)+34.0*(n.y-0.5)-reach)/46.0)*(0.35+0.65*ease((reach/spread-0.35)/0.6))*(1.0-ease((progress-0.5)/0.5))*0.8*ease(progress/0.08)),o);
	}
	vec2 e = (p-center-vec2(0.0,6.0))/vec2(225.0,26.0);
	float shadow = exp(-pow(dot(e,e),1.2))*0.42*ease((progress-0.25)/0.6);
	o = over(vec4(INK*0.6*shadow,shadow),o);
	COLOR = o*COLOR.a;
}
