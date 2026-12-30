shader_type canvas_item;
// Vệt sáng chéo lướt qua hình của một nút (KiemTheMobile#300). Chỉ sáng trên thân đặc của hình: bóng đổ và phần trong suốt không sáng.
uniform float at = 0.0;        // tâm vệt theo bề ngang hình, 0 là mép trái
const float HALF = 0.23;       // nửa bề rộng vệt
const float LEAN = 0.325;      // nghiêng 18 độ

void fragment() {
	float off = abs(UV.x+(UV.y-0.5)*LEAN-at)/HALF;
	float light = off<0.1 ? mix(0.67,0.4,off*10.0) : 0.4*max(0.0,1.0-(off-0.1)/0.9);
	light *= smoothstep(0.94,1.0,texture(TEXTURE,UV).a)*(1.0-smoothstep(0.84,0.92,UV.y));    // nhãn tên đè lên phần đáy hình
	COLOR = vec4(mix(vec3(1.0,0.953,0.81),vec3(1.0,0.984,0.91),1.0-smoothstep(0.0,0.1,off)),light);
}
