shader_type spatial;
render_mode unshaded;

uniform vec4 tint : source_color;
varying float face_light;

void vertex() {
	vec3 normal_world = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	face_light = 0.66 + 0.34 * max(dot(normal_world, normalize(vec3(-0.45, 0.78, 0.42))), 0.0);
}

void fragment() {
	ALBEDO = tint.rgb * face_light;
}
