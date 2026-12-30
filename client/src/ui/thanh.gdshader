shader_type canvas_item;
// Lớp phủ thanh máu (KiemTheMobile#416, #430): đoạn màu kem khi mất máu, ánh ngọc khi hồi, viền đỏ thở khi sắp cạn. Không có gì để vẽ thì ẩn.
// COLOR.r = 1 là nét viền, 0 là ruột thanh.
uniform sampler2D vet : repeat_enable, filter_linear;    // vet-muc.png, không có thì mép đoạn kem thẳng
uniform float day = 1.0;                                 // mức đang hiện
uniform float tre = 1.0;                                 // cuối đoạn kem: phần vừa mất, hoặc phần vừa hồi chưa lấp tới
uniform float hoi = 0.0;                                 // 1 là vừa hồi
uniform float nguy = 0.0;                                // 0..1, độ đỏ của viền lúc máu thấp
uniform vec2 co = vec2(400.0,20.0);
uniform vec2 long = vec2(0.0,400.0);                     // mép trái và phải của lòng thanh khi đầy
uniform float nhoe = 0.0;                                // độ nhòe mực ở mép đoạn kem

void fragment() {
	vec2 p = UV*co;
	float so = (texture(vet,p/90.0).r-0.5)*co.y*nhoe;
	float mep = mix(long.x,long.y,day);                  // kem lấn vào ruột 1 điểm cho kín chỗ làm tròn
	float kem = step(mep-1.0,p.x)*smoothstep(-0.5,0.5,mix(long.x,long.y,tre)-p.x+so*step(0.001,tre-day));
	vec4 ngoc = vec4(mix(vec3(0.45,0.82,0.62),vec3(0.86,1.0,0.92),smoothstep(mep-0.2*co.x,mep,p.x)),hoi*step(p.x,mep));
	vec4 ra = mix(ngoc,vec4(1.0,0.81,0.58,1.0),kem);
	ra.a *= 0.92;
	COLOR = mix(ra,vec4(0.93,0.24,0.14,nguy),step(0.5,COLOR.r));
}
