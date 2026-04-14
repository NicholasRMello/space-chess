// glow.gdshader
// Glow pulsante nas casas destacadas (movimentos válidos).
// Aplique no ColorRect "Highlight" de cada Square.

shader_type canvas_item;

uniform vec4  glow_color  : source_color = vec4(0.0, 0.898, 1.0, 1.0); // #00E5FF
uniform float pulse_speed : hint_range(0.5, 5.0) = 2.0;
uniform float min_alpha   : hint_range(0.0, 1.0) = 0.2;
uniform float max_alpha   : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	float pulse = (sin(TIME * pulse_speed) * 0.5 + 0.5); // 0..1
	float alpha = mix(min_alpha, max_alpha, pulse);

	// Borda mais brilhante que o centro
	vec2 center = abs(UV - 0.5) * 2.0; // 0 no centro, 1 nas bordas
	float edge = max(center.x, center.y);
	float rim = smoothstep(0.55, 1.0, edge) * 0.4;

	COLOR = vec4(glow_color.rgb, alpha + rim);
}
