shader_type spatial;
render_mode cull_back;

// Procedural realistic/painterly eye shader for MakeHuman eyeball spheres.
// Assumes the character faces +Z in Godot model space (forward cornea is +Z).
uniform vec4 iris_color : source_color = vec4(0.32, 0.22, 0.13, 1.0);
uniform vec4 sclera_color : source_color = vec4(0.92, 0.90, 0.86, 1.0);
uniform float iris_radius : hint_range(0.15, 0.55) = 0.34;
uniform float pupil_radius : hint_range(0.05, 0.30) = 0.15;

varying vec3 v_obj_normal;

void vertex() {
	v_obj_normal = normalize(NORMAL);
}

void fragment() {
	vec3 n = normalize(v_obj_normal);
	// Distance from forward gaze direction (+Z in Godot after glTF import)
	float fwd = clamp(n.z, -1.0, 1.0);
	float r = sqrt(max(0.0, 1.0 - fwd * fwd));

	vec3 col = sclera_color.rgb;
	if (fwd > 0.0) {
		float limbal = smoothstep(iris_radius + 0.03, iris_radius - 0.02, r);
		float inner = smoothstep(iris_radius - 0.02, iris_radius - 0.08, r);
		float pupil = smoothstep(pupil_radius + 0.02, pupil_radius - 0.02, r);

		vec3 ring_col = iris_color.rgb * 0.45;
		vec3 iris_grad = mix(ring_col, iris_color.rgb * 1.15, inner);
		col = mix(col, iris_grad, limbal);
		col = mix(col, vec3(0.03, 0.02, 0.02), pupil);
	}

	ALBEDO = col;
	ROUGHNESS = 0.08;
	SPECULAR = 0.85;
}
