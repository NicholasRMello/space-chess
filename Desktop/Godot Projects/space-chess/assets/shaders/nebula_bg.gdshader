// nebula_bg.gdshader
// Fundo de nebulosa animada com noise em camadas.
// Aplique num ColorRect que ocupe toda a tela (z_index = -1).

shader_type canvas_item;

uniform float time_scale : hint_range(0.0, 2.0) = 0.08;
uniform vec4 color_deep  : source_color = vec4(0.039, 0.059, 0.173, 1.0);  // #0A0F2C
uniform vec4 color_nebula: source_color = vec4(0.0,   0.18,  0.35,  1.0);  // azul-cyan profundo
uniform vec4 color_glow  : source_color = vec4(0.0,   0.565, 0.62,  0.35); // cyan translúcido

// Hash simples para noise procedural
float hash(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

// Value noise 2D
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f); // smoothstep

	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));

	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// FBM — Fractional Brownian Motion (noise em camadas)
float fbm(vec2 p) {
	float value = 0.0;
	float amplitude = 0.5;
	float frequency = 1.0;
	for (int i = 0; i < 5; i++) {
		value += amplitude * noise(p * frequency);
		amplitude *= 0.5;
		frequency *= 2.0;
	}
	return value;
}

void fragment() {
	vec2 uv = UV;
	float t = TIME * time_scale;

	// Duas camadas de nebulosa em deriva
	float n1 = fbm(uv * 3.0 + vec2(t * 0.3, t * 0.15));
	float n2 = fbm(uv * 5.0 - vec2(t * 0.1, t * 0.25) + vec2(n1 * 0.6));

	// Estrelas: pontos de noise de alta frequência
	float stars = pow(noise(uv * 120.0 + vec2(t * 0.02)), 18.0) * 1.8;
	stars += pow(noise(uv * 80.0  - vec2(t * 0.01, t * 0.03)), 20.0) * 1.2;

	// Mistura de cores
	vec4 col = mix(color_deep, color_nebula, n1 * 0.5);
	col = mix(col, color_glow, n2 * n1 * 0.6);
	col.rgb += vec3(stars);
	col.a = 1.0;

	COLOR = col;
}
