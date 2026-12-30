shader_type canvas_item;
render_mode unshaded;

// Both atlas strips have identical native dimensions and UV wrapping. The
// old texture is retained only during the transition; the Sprite2D always
// owns the incoming texture. Blend premultiplied samples to prevent opaque
// or dark outlines around transparent buildings, clouds and the sun.
uniform sampler2D departing_texture : source_color, repeat_enable, filter_nearest;
uniform float transition_progress : hint_range(0.0, 1.0) = 0.0;
varying vec4 weather_tint;

void vertex() {
	// CanvasItem modulate/self_modulate (including the gradual weather tint).
	weather_tint = COLOR;
}

void fragment() {
	vec4 old_sample = texture(departing_texture, UV);
	vec4 new_sample = texture(TEXTURE, UV);
	vec4 old_premul = vec4(old_sample.rgb * old_sample.a, old_sample.a);
	vec4 new_premul = vec4(new_sample.rgb * new_sample.a, new_sample.a);
	vec4 result = mix(old_premul, new_premul, transition_progress);
	COLOR = vec4(result.rgb / max(result.a, 0.00001), result.a) * weather_tint;
}
