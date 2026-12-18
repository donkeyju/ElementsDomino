shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec4 col : source_color;
uniform bool bishop = false;
varying vec3 normal_world;
varying vec3 point;
void vertex() {
	normal_world = MODEL_NORMAL_MATRIX * NORMAL;
	point = VERTEX;
}
void fragment() {
	float l = dot(normalize(normal_world), normalize(vec3(-0.61, 0.92, 0.34)));
	ALBEDO = col.rgb * (l > 0.63 ? 1.0 : (l > 0.03 ? 0.71 : 0.41));
	if (bishop && point.y > 1.064 && abs(point.x - (point.y - 1.078) * 0.73) < 0.033) {
		ALBEDO = vec3(0.075, 0.075, 0.13);
	}
}
