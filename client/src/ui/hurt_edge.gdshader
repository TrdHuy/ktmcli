shader_type canvas_item;
// Rìa màn đỏ khi trúng đòn (KiemTheMobile#430). hurt_edge.gd chỉ vẽ bốn dải mép nên giữa màn không tốn gì.
uniform float power = 0.0;
uniform float reach = 0.2;                               // bề dày so với cạnh ngắn, bằng dải đã vẽ
uniform vec2 view = vec2(2230.0,1080.0);

void fragment() {
	vec2 at = SCREEN_UV*view;
	vec2 near = max(vec2(0.0),1.0-min(at,view-at)/(reach*min(view.x,view.y)));
	float edge = min(1.0,length(near*near));
	COLOR = vec4(0.72,0.04,0.1,edge*power);
}
