shader_type canvas_item;
// Vòng sáng ngọc nở dưới chân khi hồi máu (KiemTheMobile#430). Tâm chân ở giữa, 5/6 chiều cao hình.
uniform float age = 1.0;

void fragment() {
	vec2 p = vec2(UV.x*2.0-1.0,(UV.y-0.8333)*6.0);
	float fade = (1.0-age)*(1.0-age);
	float r = length(p);
	float reach = mix(0.35,0.86,1.0-(1.0-age)*(1.0-age));
	float line = exp(-pow((r-reach)*22.0,2.0))+0.45*exp(-pow((r-reach)*7.0,2.0));
	float pool = 0.35*smoothstep(reach,0.0,r);
	vec2 q = vec2((UV.x*2.0-1.0)/0.42,(UV.y-0.5)/0.42);
	float veil = 0.3*exp(-dot(q,q)*1.6);
	COLOR = vec4(mix(vec3(0.42,1.0,0.36),vec3(0.86,1.0,0.7),clamp(line,0.0,1.0)*0.6),clamp((line+pool+veil)*fade,0.0,1.0));
}
