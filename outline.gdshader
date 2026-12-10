// 도트 외곽선: 화면 전체에 덮는 판. 깊이(카메라에서 거리)가 갑자기 바뀌는 곳 = 물체 테두리 → 1도트 어두운 선
shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, skip_vertex_transform;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform float gap = 0.3;          // 이만큼(칸 단위) 깊이가 차이 나면 테두리
uniform vec4 line_color : source_color = vec4(0.05, 0.055, 0.08, 1.0);

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 0.0, 1.0);
}

float lin(vec2 uv, mat4 ip) {
	float d = texture(depth_texture, uv).r;
	vec3 ndc = vec3(uv * 2.0 - 1.0, d * 2.0 - 1.0);
	vec4 v = ip * vec4(ndc, 1.0);
	return -v.z / v.w;
}

void fragment() {
	vec2 px = 1.0 / VIEWPORT_SIZE;
	float c = lin(SCREEN_UV, INV_PROJECTION_MATRIX);
	float m = c;
	m = min(m, lin(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX));
	m = min(m, lin(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX));
	m = min(m, lin(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX));
	m = min(m, lin(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX));
	// 이웃이 나보다 훨씬 가까우면, 나는 그 물체 바로 바깥 → 테두리
	ALBEDO = line_color.rgb;
	ALPHA = c - m > gap ? line_color.a : 0.0;
}
