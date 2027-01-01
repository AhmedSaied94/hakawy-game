shader_type spatial;
// The iron shutter of the café: old paint, the name on it, and nothing of it above the roller.

uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D letters : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// The middle and the size of the name, in metres from the middle of the lower edge.
uniform vec4 letters_at = vec4(0.0, 1.4, 1.2, 0.9);
// As high as this, in the world, the shutter is rolled up.
uniform float roller = 2.72;
uniform float paint_size = 1.1;

varying vec3 spot;
varying vec3 world_spot;

void vertex() {
	spot = VERTEX;
	world_spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (world_spot.y > roller) {
		discard;
	}
	vec3 color = texture(paint, spot.xy / paint_size).rgb;
	vec2 at = (spot.xy - letters_at.xy) / letters_at.zw * vec2(1.0, -1.0) + 0.5;
	vec4 word = texture(letters, at);
	float is_inside = step(0.0, at.x) * step(at.x, 1.0) * step(0.0, at.y) * step(at.y, 1.0);
	ALBEDO = mix(color, word.rgb, word.a * is_inside * 0.94);
	ROUGHNESS = 0.55;
	METALLIC = 0.1;
	SPECULAR = 0.35;
}
