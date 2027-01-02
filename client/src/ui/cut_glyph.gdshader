shader_type canvas_item;
// Tách một nút thoi vẽ sẵn (KiemTheMobile#509): nét sáng trên nền mực, viền vàng, bốn góc có hoa văn.
// glyph: chỉ giữ nét vẽ ở giữa. Không thì giữ nền và viền, xóa nét vẽ đi.
uniform bool glyph = true;
const vec3 GROUND = vec3(0.114,0.139,0.154);
const float RIM = 0.44;                                      // |x|+|y| của mép trong viền vàng
const float CORNER = 0.37;                                   // hoa văn góc bắt đầu từ đây

varying vec4 tint;                                           // độ mờ, màu của nút và các node cha

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 tone = texture(TEXTURE,UV);
	vec2 place = abs(UV-0.5);
	float inside = 1.0-smoothstep(RIM-0.01,RIM+0.005,place.x+place.y);
	float light = max(tone.r,max(tone.g,tone.b));
	if (glyph) {
		inside *= 1.0-step(CORNER,max(place.x,place.y));
		COLOR = vec4(tone.rgb,tone.a*inside*smoothstep(0.26,0.46,light));
	} else {
		COLOR = vec4(mix(tone.rgb,GROUND,inside*smoothstep(0.17,0.28,light)),tone.a);
	}
	COLOR *= tint;
}
