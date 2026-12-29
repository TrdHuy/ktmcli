shader_type canvas_item;
// Lớp sáng của một nút kỹ năng (KiemTheMobile#409): quét hồi chiêu, sáng khi giữ, lóe khi hồi xong, đỏ khi không dùng được và vòng lan khi ra chiêu.
// Ô vẽ rộng gấp đôi đĩa kỹ năng để vòng lan có chỗ, nên mép đĩa ở bán kính 0.5.
uniform float left = 0.0;      // phần còn phải chờ, 1 là vừa ra chiêu
uniform float glow = 0.0;
uniform float flash = 0.0;
uniform float refuse = 0.0;
uniform float wave = 1.0;      // 0 là vừa ra chiêu, 1 là vòng đã tan
const vec3 GOLD = vec3(1.0,0.86,0.5);

vec4 over(vec4 below,vec3 tone,float amount) {
	return vec4(mix(below.rgb*below.a,tone,amount)/max(below.a+amount-below.a*amount,0.001),below.a+amount-below.a*amount);
}

void fragment() {
	vec2 at = UV*2.0-1.0;
	float reach = length(at);
	float soft = fwidth(reach);
	float disc = 1.0-smoothstep(0.5-soft,0.5+soft,reach);
	float turn = fract(atan(at.x,-at.y)/TAU);
	// Phần tối co lại theo chiều kim đồng hồ, mép quét có một vệt sáng.
	float passed = 1.0-left;
	float waiting = step(0.001,left);
	vec4 paint = vec4(0.03,0.05,0.07,disc*waiting*step(passed,turn)*0.74);
	float edge = waiting*disc*smoothstep(0.022,0.0,abs(turn-passed))*smoothstep(0.02,0.4,reach);
	paint = over(paint,GOLD,edge*0.85);
	paint = over(paint,vec3(1.0,0.84,0.45),disc*glow*(0.1+0.6*smoothstep(0.2,0.52,reach)));
	paint = over(paint,vec3(0.86,0.1,0.07),disc*refuse*(0.3+0.45*smoothstep(0.1,0.5,reach)));
	// Lóe: một dải sáng chạy chéo qua đĩa rồi tắt.
	float band = smoothstep(0.24,0.0,abs(at.x*0.7+at.y*0.7-(1.0-flash)*1.5+0.75));
	paint = over(paint,vec3(1.0,0.98,0.9),disc*step(0.001,flash)*min(1.0,band*0.9+flash*0.3));
	float ring = 0.5+0.44*wave;
	float trail = smoothstep(ring-0.26,ring,reach)*step(reach,ring)*0.35;
	paint = over(paint,GOLD,step(wave,0.999)*(1.0-wave)*max(smoothstep(0.06,0.0,abs(reach-ring)),trail));
	COLOR = paint*COLOR;
}
