// 도미노 도트 질감 (시안 12-18): 바닥 돌판과 같은 점 크기(칸 1개 = 24점)로 면마다 그림을 그림
//  상아색 면 + 어두운 모서리 + 위·왼쪽 밝은 줄 + 잔 얼룩, 앞뒤 면은 가운데 나눔 홈 + 양쪽 주사위 눈
//  속성 도미노: 몸은 상아색, 나눔 홈이 속성 색 띠 + 눈도 속성 색, 옆면·윗면은 속성 색 (위에서 봐도 구분)
//  명암은 block_shade 와 같은 면 방향 3단계
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec3 size = vec3(0.32, 1.4, 0.9);   // 상자 크기 (x 두께, y 높이, z 폭)
uniform vec4 body : source_color = vec4(0.98, 0.94, 0.81, 1.0);
uniform vec4 accent : source_color = vec4(0.13, 0.11, 0.14, 1.0);   // 눈·띠 색
uniform bool has_el = false;
uniform int pips_a = 3;
uniform int pips_b = 5;
uniform float ppu = 24.0;   // 1칸당 점 수

varying vec3 lp;
varying vec3 ln;
varying vec3 wn;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

// 주사위 눈: 3x3 자리 중 n 에 맞는 자리인지
bool pip_on(int n, int gx, int gy) {
	if (n == 1) return gx == 1 && gy == 1;
	if (n == 2) return (gx == 0 && gy == 0) || (gx == 2 && gy == 2);
	if (n == 3) return gx == gy;
	if (n == 4) return gx != 1 && gy != 1;
	if (n == 5) return (gx != 1 && gy != 1) || (gx == 1 && gy == 1);
	if (n == 6) return gx != 1;
	return false;
}

void fragment() {
	vec3 an = abs(ln);
	vec2 uv;
	vec2 wh;
	int face;   // 0 앞뒤(큰 면) 1 위아래 2 옆
	if (an.x > an.y && an.x > an.z) { uv = vec2(lp.z + size.z * 0.5, lp.y + size.y * 0.5); wh = size.zy; face = 0; }
	else if (an.y > an.z) { uv = vec2(lp.z + size.z * 0.5, lp.x + size.x * 0.5); wh = size.zx; face = 1; }
	else { uv = vec2(lp.x + size.x * 0.5, lp.y + size.y * 0.5); wh = size.xy; face = 2; }
	vec2 P = floor(uv * ppu);
	vec2 N = floor(wh * ppu);
	float d = min(min(P.x, P.y), min(N.x - 1.0 - P.x, N.y - 1.0 - P.y));
	vec3 base = body.rgb;
	if (has_el && face != 0) base = accent.rgb;   // 옆면·윗면은 속성 색
	vec3 c = base;
	if (hash(P + float(face) * 17.0) < 0.035) c *= 0.94;   // 잔 얼룩
	if (face == 0) {
		float mid = floor(N.y * 0.5);
		float band = has_el ? 1.0 : 0.0;
		if (P.y >= mid - band && P.y <= mid + band) c = has_el ? accent.rgb : base * 0.55;   // 나눔 홈 / 속성 띠
		else if (P.y == mid + band + 1.0) c = base * 1.06;
		else {
			// 눈: 아래 반쪽 pips_a, 위 반쪽 pips_b. 각 반쪽 안 3x3 자리, 눈 하나 = 2x2점
			bool top = P.y > mid;
			float y0 = top ? mid + band + 2.0 : 2.0;
			float y1 = top ? N.y - 3.0 : mid - band - 2.0;
			float x0 = 3.0;
			float x1 = N.x - 4.0;
			int n = top ? pips_b : pips_a;
			for (int gy = 0; gy < 3; gy++) {
				for (int gx = 0; gx < 3; gx++) {
					if (!pip_on(n, gx, gy)) continue;
					vec2 cc = floor(vec2(mix(x0, x1, float(gx) * 0.5), mix(y0, y1, float(gy) * 0.5)));
					vec2 q = P - cc;
					if (q.x >= 0.0 && q.x <= 1.0 && q.y >= 0.0 && q.y <= 1.0) c = accent.rgb;
				}
			}
		}
	}
	if (d < 0.5) c = base * 0.5;   // 어두운 모서리
	else if (d < 1.5 && (P.y >= N.y - 2.0 || P.x < 1.5)) c = base * 1.08 + 0.02;   // 위·왼쪽 밝은 줄 (깎인 모서리)
	vec3 n = normalize(wn);
	float l = dot(n, normalize(vec3(-0.45, 0.85, 0.55)));
	float k = l > 0.6 ? 1.0 : (l > 0.05 ? 0.78 : 0.56);
	ALBEDO = c * k;
}
