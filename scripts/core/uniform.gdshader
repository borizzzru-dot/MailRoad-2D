shader_type canvas_item;
render_mode unshaded;

// A three-stop dye ramp restricted to the postal blues in the 91-frame
// atlas. Neither atlas data nor modulate.a (blink after damage) is changed.
uniform vec4 shade : source_color;
uniform vec4 mid : source_color;
uniform vec4 highlight : source_color;

void fragment() {
	vec3 src = COLOR.rgb;
	float cool = smoothstep(0.02, 0.12, src.b - src.r)
			   * smoothstep(0.002, 0.045, src.b - src.g);
	float v = clamp((src.b - 0.08) * 1.31, 0.0, 1.0);
	vec3 fabric = mix(shade.rgb, mid.rgb, clamp(v * 1.8, 0.0, 1.0));
	fabric = mix(fabric, highlight.rgb, smoothstep(0.53, 1.0, v));
	fabric *= smoothstep(0.0, 0.17, src.b);
	COLOR.rgb = mix(src, fabric, cool);
}
