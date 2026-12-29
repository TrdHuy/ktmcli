shader_type canvas_item;
// Cung sáng trên vành cần điều khiển, quay theo hướng kéo (KiemTheMobile#409). Ô vẽ rộng 1,3 lần vành.
uniform vec2 aim = vec2(0.0);  // hướng và độ mạnh, dài 1 là kéo hết cỡ
uniform float hold = 0.0;      // 1 khi đang giữ

void fragment() {
	vec2 at = (UV-0.5)*2.6;
	float reach = length(at);
	float force = min(1.0,length(aim));
	float along = dot(at,aim)/max(0.001,reach*force);
	float fan = smoothstep(0.62,1.0,along);
	float rim = smoothstep(0.1,0.0,abs(reach-0.985));
	float halo = smoothstep(0.34,0.0,abs(reach-0.985));
	float beam = smoothstep(0.25,0.95,reach)*(1.0-smoothstep(0.95,1.0,reach));
	float lit = hold*rim*0.3+step(0.001,force)*force*fan*(rim+halo*0.45+beam*0.4);
	COLOR = vec4(mix(vec3(1.0,0.76,0.32),vec3(1.0,0.96,0.8),rim*fan),min(1.0,lit))*COLOR;
}
