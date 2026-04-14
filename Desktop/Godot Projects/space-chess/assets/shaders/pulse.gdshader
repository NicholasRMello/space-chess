// pulse.gdshader
// Pulsação vermelha no Rei quando está em xeque.
// Aplique no Sprite2D da peça Rei (como ShaderMaterial).

shader_type canvas_item;

uniform float pulse_speed : hint_range(1.0, 8.0) = 4.0;
uniform float intensity   : hint_range(0.0, 1.0) = 0.0; // 0 = normal, 1 = xeque
uniform vec4  pulse_color : source_color = vec4(1.0, 0.15, 0.1, 1.0); // vermelho

void fragment() {
	vec4 tex = texture(TEXTURE, UV);

	float pulse = sin(TIME * pulse_speed) * 0.5 + 0.5; // 0..1
	vec3 tinted = mix(tex.rgb, pulse_color.rgb, pulse * intensity * 0.7);

	COLOR = vec4(tinted, tex.a);
}
