shader_type canvas_item;
// Hai bên màn đỏ khi trúng đòn (KiemTheMobile#430): elip rỗng ở giữa nên bốn góc đậm nhất, giữa mép trên và mép dưới thì trong.
uniform float power = 0.0;
uniform vec2 view = vec2(2230.0,1080.0);
varying vec2 at;

void vertex() {
	at = VERTEX/view*2.0-1.0;
}

void fragment() {
	float far = sqrt(at.x*at.x+0.62*at.y*at.y);
	COLOR = vec4(0.62,0.08,0.09,0.82*smoothstep(0.0,1.0,(far-0.8)/0.46)*power);
}
