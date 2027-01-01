// Skin and cloth. The colours are painted on the body; their alpha says how much it shines.
shader_type spatial;

void vertex() {
	// The simple renderer takes colours as they are, the others want them linear.
	if (!OUTPUT_IS_SRGB) {
		COLOR.rgb = mix(pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), COLOR.rgb / 12.92, lessThan(COLOR.rgb, vec3(0.04045)));
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(0.86, 0.3, COLOR.a);
	SPECULAR = mix(0.25, 0.6, COLOR.a);
	RIM = 0.35;
	RIM_TINT = 0.6;
}
