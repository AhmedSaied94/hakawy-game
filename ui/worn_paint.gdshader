shader_type canvas_item;
// Worn paint for large Rakkas headings (27px and up). Not for text people read.

uniform sampler2D chips : repeat_enable, filter_linear_mipmap;
uniform float tile_size = 220.0;
uniform float amount : hint_range(0.0, 1.0) = 0.7;

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	COLOR.a *= 1.0 - texture(chips, place / tile_size).a * amount;
}
