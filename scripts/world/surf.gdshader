shader_type spatial;
render_mode world_vertex_coords, cull_back, specular_disabled;

uniform vec3 deep : source_color;
uniform vec3 foam : source_color;
varying vec2 coast;

void vertex() {
	coast = VERTEX.xz;
}

void fragment() {
	// Short, stepped brush strokes. World coordinates keep the surf continuous across gates.
	vec2 p = floor(coast * vec2(4.0, 12.0)) / vec2(4.0, 12.0);
	float t = TIME * 0.65;
	float line = p.y + 0.26 * sin(p.x * 0.8 + t) + 0.14 * sin(p.x * 1.7 - t);
	float swell = sin(line * 3.0 - 2.0 * t) + 0.6 * sin(p.x * 2.3 - p.y * 3.6 + t);
	float offshore = smoothstep(10.0, 17.0, -p.y);
	float band = 0.5 + 0.5 * sin(line * 1.2 - t);
	float lip = 1.0 - smoothstep(0.08, 0.22, abs(line + 11.4 + 0.36 * sin(t)));
	float ripple = smoothstep(1.23, 1.44, swell);
	vec3 color = mix(deep * 1.6, deep * 0.6, offshore);
	color += foam * (floor(band * 4.0) * 0.015 + ripple * 0.26 + lip * 0.37);
	// Broken gold reflections, sparse enough to keep the beds legible.
	float crest = sin(p.y * 16.1 + t * 2.4 + sin(p.x * 2.1)) + sin(p.x * 1.8 - t + p.y * 3.0);
	float sparkle = smoothstep(1.77, 1.98, crest) * smoothstep(3.0, 13.0, -p.y);
	color += vec3(0.88, 0.54, 0.22) * sparkle;
	ALBEDO = color;
	EMISSION = color * 0.40;
	ALPHA = mix(0.56 + ripple * 0.3, 1.0, offshore);
}
