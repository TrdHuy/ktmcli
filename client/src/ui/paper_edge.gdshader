shader_type canvas_item;
// Tờ giấy có mép loang (KiemTheMobile#409): lấy một mảnh của chung/nen rồi làm mờ bốn mép, lởm chởm nhẹ như giấy thấm nước.
uniform vec4 part = vec4(0.0,0.0,1.0,1.0);    // mảnh của hình: góc trên trái, rồi cỡ
uniform vec2 soft = vec2(0.12,0.25);          // bề rộng của mép loang so với bề ngang và bề cao
uniform float strength = 0.94;

float grain(vec2 at) {
	vec2 cell = floor(at);
	vec2 t = smoothstep(0.0,1.0,fract(at));
	vec4 four = fract(sin(vec4(dot(cell,vec2(127.1,311.7)),dot(cell+vec2(1.0,0.0),vec2(127.1,311.7)),
		dot(cell+vec2(0.0,1.0),vec2(127.1,311.7)),dot(cell+1.0,vec2(127.1,311.7))))*43758.5453);
	return mix(mix(four.x,four.y,t.x),mix(four.z,four.w,t.x),t.y);
}

void fragment() {
	vec2 wave = vec2(grain(UV*vec2(9.0,5.0)),grain(UV*vec2(11.0,6.0)+7.0))*soft*0.8;
	vec2 inside = min(UV,1.0-UV)-wave;
	vec2 edge = smoothstep(vec2(0.0),soft,inside);
	COLOR = vec4(texture(TEXTURE,part.xy+UV*part.zw).rgb,edge.x*edge.y*strength)*COLOR;
}
