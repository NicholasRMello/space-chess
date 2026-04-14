// shockwave.gdshader
// Onda de choque radial para ativação de power-ups.
// Aplique num ColorRect de tela cheia (CanvasLayer).
// Controle via parâmetro "progress" (0..1) animado por Tween.

shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2  center   = vec2(0.5, 0.5);
uniform float thickness: hint_range(0.01, 0.3) = 0.08;
uniform vec4  wave_color: source_color = vec4(0.0, 0.898, 1.0, 0.6);

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float dist = distance(UV, center);

	// Anel expansivo
	float ring_radius = progress;
	float ring = smoothstep(ring_radius - thickness, ring_radius, dist)
			   * smoothstep(ring_radius + thickness * 0.3, ring_radius, dist);

	// Fade à medida que expande
	float fade = 1.0 - progress;
	vec4 col = mix(base, wave_color, ring * fade * wave_color.a);
	col.a = base.a + ring * fade * 0.5;

	COLOR = col;
}
