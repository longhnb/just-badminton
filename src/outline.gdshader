shader_type spatial;
// Inverted-hull outline, constant screen-space thickness with a slight hand-drawn wobble.
render_mode unshaded, cull_front;
uniform vec4 color : source_color = vec4(0.02, 0.02, 0.03, 1.0);
uniform float width = 0.0048;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 vn = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	vec2 dir = (PROJECTION_MATRIX * vec4(vn, 0.0)).xy;
	if (length(dir) > 0.0001) {
		dir = normalize(dir);
		dir.x *= VIEWPORT_SIZE.y / VIEWPORT_SIZE.x;
		float wob = 0.85 + 0.3 * fract(sin(dot(VERTEX.xyz, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		clip.xy += dir * width * wob * clip.w;
	}
	POSITION = clip;
}

void fragment() {
	ALBEDO = color.rgb;
}
