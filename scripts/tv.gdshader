// Tela da TV: desligada, chuvisco ou desenho animado do robô de braços.
shader_type spatial;
render_mode unshaded;

uniform int mode = 0;   // 0 desligada, 1 chuvisco, 2 desenho
uniform float t = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	vec3 c = vec3(0.04, 0.04, 0.09);
	if (mode == 0) {
		// reflexo fraquinho na tela apagada
		c += vec3(0.06) * smoothstep(0.1, 0.0, abs(uv.x - 0.25 + uv.y * 0.15));
	} else if (mode == 1) {
		float n = hash(floor(uv * vec2(160.0, 90.0)) + floor(t * 30.0));
		c = vec3(n) * 0.9;
	} else {
		c = vec3(0.17, 0.12, 0.42);
		// faixas coloridas embaixo
		if (uv.y > 0.86) {
			int k = int(uv.x * 5.0);
			c = k == 0 ? vec3(1.0, .36, .56) : k == 1 ? vec3(1.0, .82, .25) : k == 2 ? vec3(.24, .9, .88) : k == 3 ? vec3(.18, .8, .44) : vec3(.54, .3, 1.0);
		}
		// robô com braços balançando
		vec2 p = vec2(uv.x * 16.0 / 9.0, uv.y);
		vec2 b = vec2((0.5 + sin(t * 2.0) * 0.23) * 16.0 / 9.0, 0.44);
		float d = length(p - b);
		if (d < 0.18) c = vec3(.79, .83, .9);
		if (abs(p.x - b.x + 0.06) < 0.03 && abs(p.y - b.y + 0.03) < 0.03) c = vec3(.24, .9, .88);
		if (abs(p.x - b.x - 0.06) < 0.03 && abs(p.y - b.y + 0.03) < 0.03) c = vec3(.24, .9, .88);
		for (int k = 0; k < 4; k++) {
			float fk = float(k) - 1.5;
			float yy = b.y + 0.15 + (p.x - b.x) * (p.x - b.x) * 0.0;
			vec2 q = p - b - vec2(fk * 0.12, 0.22 + sin(t * 6.0 + float(k)) * 0.04);
			if (length(q) < 0.03) c = vec3(.54, .58, .65);
			for (float s = 0.0; s < 1.0; s += 0.1) {
				vec2 a = b + vec2(fk * 0.12 * s, 0.1 + 0.12 * s + sin(t * 6.0 + float(k)) * 0.04 * s);
				if (length(p - a) < 0.018) c = vec3(.54, .58, .65);
			}
		}
		c *= 0.92 + 0.08 * sin(uv.y * 400.0);
	}
	ALBEDO = c;
	EMISSION = c * 0.6;
}
