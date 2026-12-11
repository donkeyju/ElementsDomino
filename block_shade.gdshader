// 도미노 명암: 빛 계산 대신 면 방향에 따라 밝기를 3단계로만 나눔 → 면이 또렷하게 갈리는 도트 느낌
// (넘어지며 돌아가도 늘 '지금 위를 보는 면'이 가장 밝음)
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 col : source_color = vec4(1.0);
varying vec3 wn;

void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	vec3 n = normalize(wn);
	float l = dot(n, normalize(vec3(-0.45, 0.85, 0.55)));
	float k = l > 0.6 ? 1.0 : (l > 0.05 ? 0.78 : 0.56);
	ALBEDO = col.rgb * k;
}
