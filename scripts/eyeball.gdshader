shader_type spatial;
// Olho realista: projeta a foto de um olho (textura CC0 do MakeHuman) na frente de uma esfera.
uniform sampler2D eye_tex : source_color, filter_linear_mipmap;
uniform vec2 center = vec2(0.703, 0.293);  // centro da íris na textura
uniform float span = 0.36;                  // quanto da textura cobre a frente da esfera
uniform vec2 look = vec2(0.0);              // para onde o olho olha (-1..1)
uniform vec4 iris_tint : source_color = vec4(1.0);
uniform float glow = 0.0;
varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec3 n = normalize(lp);
	vec2 p = n.xy - look * 0.35;
	vec2 uv = center + vec2(p.x, -p.y) * span * 0.5;
	vec3 c = texture(eye_tex, uv).rgb;
	if (n.z < 0.15) {
		c = mix(texture(eye_tex, center + vec2(0.16, 0.12)).rgb, c, smoothstep(-0.1, 0.15, n.z));
	}
	float d = length(p);
	float iris = 1.0 - smoothstep(0.26, 0.3, d);
	c = mix(c, c * iris_tint.rgb * 1.6, iris * iris_tint.a);
	ALBEDO = c;
	ROUGHNESS = 0.08;
	SPECULAR = 0.7;
	EMISSION = c * iris * glow;
}
