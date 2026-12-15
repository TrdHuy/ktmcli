shader_type canvas_item;

// Only the equipment layers carry a nonzero emission coefficient.
varying vec3 emission;
void vertex() {
	emission = INSTANCE_CUSTOM.rgb;
}
void fragment() {
	COLOR.rgb *= vec3(1.0) + emission * COLOR.a * COLOR.a;
}
