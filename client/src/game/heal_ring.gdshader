shader_type canvas_item;
// Hai vòng ngọc bẹt dưới chân khi hồi máu (KiemTheMobile#430). Gốc tọa độ là chân nhân vật.
uniform float age = 1.0;
uniform vec4 plate = vec4(-113.0,-67.0,226.0,110.0);
const float FLAT = 0.325;                                // cao so với rộng

// Khoảng cách tới đường elip có nửa bề ngang r, tính bằng điểm ảnh.
float away(vec2 p, float r) {
	float e = max(length(vec2(p.x,p.y/FLAT)),0.001);
	return abs(e-r)/length(vec2(p.x,p.y/(FLAT*FLAT))/e);
}

void fragment() {
	vec2 p = plate.xy+UV*plate.zw;
	float grow = 1.0-pow(1.0-min(age/0.44,1.0),3.0);
	float wide = 105.0*mix(0.2,1.0,grow);
	float fade = 1.0-smoothstep(0.3,1.0,age);
	float outer = (1.0-smoothstep(0.5,1.7,away(p,wide)))*mix(0.75,1.0,exp(-age*9.0))*fade;
	float inner = (1.0-smoothstep(1.2,2.8,away(p,wide*0.67)))*0.8*fade;
	float e = length(vec2(p.x,p.y/FLAT))/(wide*0.67);
	float pool = 0.42*(1.0-smoothstep(0.75,1.0,e))*fade;
	float haze = 0.4*exp(-dot(p+vec2(0.0,12.0),p+vec2(0.0,12.0))/1150.0)*(1.0-smoothstep(0.0,0.3,age));
	vec4 mixed = vec4(0.13,0.42,0.31,max(pool,haze));
	mixed = mix(mixed,vec4(0.58,0.92,0.78,1.0),inner);
	COLOR = mix(mixed,vec4(0.86,1.0,0.88,1.0),outer);
}
