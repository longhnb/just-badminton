shader_type spatial;
// Flat two-tone cel shading. `faceted` derives the normal per triangle (low-poly hair shards).
render_mode specular_disabled;
uniform vec4 albedo : source_color = vec4(1.0);
uniform bool faceted = false;
uniform float shadow_amount : hint_range(0.0, 1.0) = 0.2;

void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 1.0;
	if (faceted) {
		NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	}
}

void light() {
	float d = dot(NORMAL, LIGHT);
	float band = smoothstep(-0.02, 0.10, d);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * band * (1.0 - shadow_amount * 0.0) / PI;
}
