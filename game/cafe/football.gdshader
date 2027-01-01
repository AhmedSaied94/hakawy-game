shader_type spatial;
// A leather football: twelve dark patches with five sides, twenty light ones with six.
// Every point belongs to the patch whose flat side is the first one on its way out.

uniform vec3 light_leather : source_color = vec3(0.93, 0.87, 0.75);
uniform vec3 dark_leather : source_color = vec3(0.10, 0.08, 0.08);
uniform vec3 seam : source_color = vec3(0.22, 0.17, 0.14);
uniform float seam_width = 0.022;

const float GOLDEN = 1.618034;
// How far the two kinds of patches are from the middle, compared to each other.
const float DARK_REACH = 2.32744 / 2.26728;

varying vec3 spot;

void vertex() {
	spot = normalize(VERTEX);
}

void keep_best(float reach, inout vec2 best) {
	best = reach > best.x ? vec2(reach, best.x) : vec2(best.x, max(best.y, reach));
}

void fragment() {
	vec3 way = normalize(spot);
	// The patches lie the same way on all eight sides, so one of them is enough.
	vec3 a = abs(way);
	vec2 dark = vec2(-1.0);
	vec2 light = vec2(-1.0);
	float to_dark = length(vec2(1.0, GOLDEN)) * DARK_REACH;
	float to_light = sqrt(3.0);
	for (int side = -1; side <= 1; side += 2) {
		float s = float(side);
		keep_best(dot(a, vec3(0.0, s, GOLDEN)) / to_dark, dark);
		keep_best(dot(a, vec3(s, GOLDEN, 0.0)) / to_dark, dark);
		keep_best(dot(a, vec3(GOLDEN, 0.0, s)) / to_dark, dark);
		keep_best(dot(a, vec3(0.0, GOLDEN, s / GOLDEN)) / to_light, light);
		keep_best(dot(a, vec3(GOLDEN, s / GOLDEN, 0.0)) / to_light, light);
		keep_best(dot(a, vec3(s / GOLDEN, 0.0, GOLDEN)) / to_light, light);
		keep_best(dot(a, vec3(1.0, 1.0, s)) / to_light, light);
	}
	keep_best(dot(a, vec3(1.0, -1.0, 1.0)) / to_light, light);
	keep_best(dot(a, vec3(-1.0, 1.0, 1.0)) / to_light, light);

	float blur = fwidth(dark.x) + 0.002;
	float is_dark = smoothstep(-blur, blur, dark.x - light.x);
	float edge = light.x - max(light.y, dark.x);
	float is_seam = (1.0 - smoothstep(seam_width - blur, seam_width + blur, edge)) * (1.0 - is_dark);
	vec3 leather = mix(mix(light_leather, seam, is_seam), dark_leather, is_dark);
	// Years of kicking left dust on it.
	leather *= 0.93 + 0.07 * sin(way.x * 9.0 + way.y * 5.0) * sin(way.z * 7.0 - way.y * 6.0);
	ALBEDO = leather;
	ROUGHNESS = 0.6;
}
