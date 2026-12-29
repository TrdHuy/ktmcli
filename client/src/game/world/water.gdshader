shader_type canvas_item;

// Nước không có ảnh riêng: kéo hình của chính ô nền theo dòng. Vẽ trong hệ của ảnh map: gốc ở góc trên bên trái, Y hướng xuống.
// Công thức theo bản web đã duyệt ở KiemTheMobile#368.
uniform sampler2D mask : filter_linear, repeat_disable;   // R: độ phủ nước, G: tốc độ chảy
uniform sampler2D flow : filter_linear, repeat_disable;   // cos, sin của hướng chảy
uniform vec2 map_size;
uniform vec2 flow_size;
// Bốn ô nền quanh điểm giao seam: trên trái, trên phải, dưới trái, dưới phải. at là góc trên bên trái của từng ô.
uniform sampler2D tile_0 : filter_linear, repeat_disable;
uniform sampler2D tile_1 : filter_linear, repeat_disable;
uniform sampler2D tile_2 : filter_linear, repeat_disable;
uniform sampler2D tile_3 : filter_linear, repeat_disable;
uniform vec2 at[4];
uniform vec2 part;
uniform vec2 seam;
uniform float seconds;
varying vec2 place;

float dice(vec2 v) {
	v = fract(v * vec2(123.34, 456.21));
	v += dot(v, v + 45.32);
	return fract(v.x * v.y);
}

float noise(vec2 v) {
	vec2 i = floor(v);
	vec2 f = fract(v);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(dice(i), dice(i + vec2(1.0, 0.0)), f.x), mix(dice(i + vec2(0.0, 1.0)), dice(i + 1.0), f.x), f.y);
}

// Ô nền không có mipmap nên đọc thẳng mức 0, khỏi lệch ở chỗ giáp hai ô.
vec3 ground(vec2 v) {
	v = clamp(v, vec2(0.5), map_size - 0.5);
	if (v.y < seam.y) {
		return v.x < seam.x ? textureLod(tile_0, (v - at[0]) / part, 0.0).rgb : textureLod(tile_1, (v - at[1]) / part, 0.0).rgb;
	}
	return v.x < seam.x ? textureLod(tile_2, (v - at[2]) / part, 0.0).rgb : textureLod(tile_3, (v - at[3]) / part, 0.0).rgb;
}

// Hình ở v; chạm bờ hay đá thì giữ hình gốc.
vec3 pull(vec3 still, vec2 v) {
	return mix(still, ground(v), smoothstep(0.12, 0.45, textureLod(mask, v / map_size, 0.0).r));
}

// Hai pha lệch nửa chu kỳ, mỗi pha trôi length_ px rồi mờ dần sang pha kia. Chu kỳ phải như nhau trong cả vùng, nếu không hình bị xé dần.
vec3 stream(vec3 still, vec2 p, vec2 direction, float period, float length_, vec2 grain, float shore, float shine) {
	float n = seconds / period + noise(p * 0.004) * 0.5;
	float a = fract(n);
	float b = fract(n + 0.5);
	float w = abs(2.0 * a - 1.0);
	vec3 c = mix(pull(still, p - direction * (a - 0.5) * length_), pull(still, p - direction * (b - 0.5) * length_), w);
	if (c.b > c.r) {
		float glint = mix(noise((p - direction * a * length_) * grain + floor(n) * 3.7),
			noise((p - direction * b * length_) * grain + floor(n + 0.5) * 5.3 + 9.0), w);
		c += vec3(0.55, 0.8, 0.85) * smoothstep(0.60, 0.92, glint) * shine * shore;
	}
	return c;
}

void vertex() {
	place = VERTEX;
}

void fragment() {
	vec2 p = place;
	vec2 wet = textureLod(mask, p / map_size, 0.0).rg;
	if (wet.r <= 0.02) {
		discard;
	}
	vec3 still = ground(p);
	vec3 c = still;
	float shore = smoothstep(0.03, 0.5, wet.r);
	if (wet.g < 0.03) {
		// Nước lặng: gợn tại chỗ.
		vec2 ripple = vec2(sin(p.y * 0.09 + seconds * 1.5) + sin(p.x * 0.05 - seconds * 1.1), cos(p.x * 0.08 + seconds * 1.3)) * 1.6;
		c = pull(still, p + ripple * shore);
		c *= 1.0 + 0.10 * shore * (noise(p * 0.05 + vec2(seconds * 0.35, -seconds * 0.25)) - 0.5);
	} else {
		// Suối chảy chậm, thác chảy nhanh, ở giữa thì trộn.
		vec2 direction = normalize(textureLod(flow, p / flow_size, 0.0).rg);
		float fast = smoothstep(0.45, 0.75, wet.g);
		if (fast < 1.0) {
			c = stream(still, p, direction, 2.6, 48.0, vec2(0.022, 0.085), shore, 0.18);
		}
		if (fast > 0.0) {
			c = mix(c, stream(still, p, direction, 0.75, 80.0, vec2(0.10, 0.02), shore, 0.34), fast);
		}
	}
	COLOR = vec4(c, smoothstep(0.02, 0.12, wet.r));
}
