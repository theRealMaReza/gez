shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Gez 3D Portrait skin & cloth shader supporting 3 visual style modes:
//   style_mode == 0 : Style A — Painterly (warm oil/manuscript shading + brush grain)
//   style_mode == 1 : Style B — In-Between (stylized oil realism, soft warm SSS)
//   style_mode == 2 : Style C — Closer to CK3 Realism (crisp PBR lighting & micro-detail)

uniform vec4 base_color : source_color = vec4(0.80, 0.62, 0.50, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.36, 0.20, 0.16, 1.0);
uniform float roughness_val : hint_range(0.05, 1.0) = 0.72;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float age_wrinkle : hint_range(0.0, 1.0) = 0.0;
uniform float skin_warmth : hint_range(0.0, 1.0) = 0.5;
uniform int style_mode = 1;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = base_color.rgb;

	// Subtle procedural texture: canvas brushstrokes in Style A, gentle cloth/skin grain in B/C
	vec2 p = v_world_pos.xy * 52.0 + v_world_pos.z * 21.0;
	float n1 = noise2(p);
	float n2 = noise2(p * 2.9 + vec2(4.1, 7.3));

	if (style_mode == 0) {
		// Painterly brush variation + warm oil glaze
		float brush = (n1 * 0.6 + n2 * 0.4) - 0.5;
		col *= 1.0 + brush * 0.12;
		col = mix(col, col * vec3(1.03, 0.98, 0.90), 0.30);
	} else if (style_mode == 1) {
		float grain = (n1 - 0.5) * 0.05;
		col *= 1.0 + grain;
	} else {
		float pore = (n2 - 0.5) * 0.06;
		col *= 1.0 + pore;
	}

	// Age wrinkle & weathered tone modulation on elder faces
	if (age_wrinkle > 0.01 && skin_warmth > 0.1) {
		float w = noise2(vec2(v_world_pos.x * 34.0, v_world_pos.y * 105.0));
		float crease = smoothstep(0.54, 0.84, w) * age_wrinkle * 0.18;
		col = mix(col, col * vec3(0.72, 0.62, 0.58), crease);
	}

	ALBEDO = col;
	ROUGHNESS = style_mode == 0 ? clamp(roughness_val + 0.18, 0.25, 0.98)
	          : (style_mode == 1 ? clamp(roughness_val + 0.08, 0.18, 0.96) : roughness_val);
	METALLIC = style_mode == 0 ? metallic_val * 0.55 : metallic_val;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	// Matte cloth gets minimal specular; skin gets gentle sheen; metallic gold gleams!
	float spec_strength = mix(0.025, 0.06, skin_warmth) + METALLIC * 0.65;

	if (style_mode == 0) {
		// Style A: Painterly warm oil portrait — soft tonal bands + warm umber shadows + golden rim
		float wrap = clamp((ndl + 0.28) / 1.28, 0.0, 1.0);
		float banded = mix(wrap, floor(wrap * 4.0 + 0.35) / 4.0, 0.42);
		vec3 lit = mix(shadow_tint.rgb * 0.38, vec3(0.95, 0.91, 0.85), banded);
		DIFFUSE_LIGHT += ALBEDO * lit * LIGHT_COLOR * ATTENUATION * 0.72;

		// Soft golden rim
		float rim = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 3.0) * max(ndl + 0.3, 0.0);
		DIFFUSE_LIGHT += ALBEDO * vec3(1.0, 0.82, 0.48) * rim * 0.22 * ATTENUATION;

		// Subtle metallic gleam on crowns/gold only
		if (METALLIC > 0.2) {
			vec3 h = normalize(LIGHT + VIEW);
			float spec = pow(max(dot(NORMAL, h), 0.0), 28.0) * METALLIC * 0.45 * max(ndl, 0.0);
			SPECULAR_LIGHT += LIGHT_COLOR * spec * ATTENUATION;
		}
	} else if (style_mode == 1) {
		// Style B: Stylized oil realism — smooth wrap with warm subsurface terminator, soft silk/gold sheen
		float wrap = clamp((ndl + 0.18) / 1.18, 0.0, 1.0);
		float sss = exp(-pow((ndl - 0.04) * 3.8, 2.0)) * skin_warmth * 0.20;
		vec3 lit = mix(shadow_tint.rgb * 0.28, vec3(0.92, 0.90, 0.88), wrap);
		lit += vec3(0.92, 0.38, 0.20) * sss;
		DIFFUSE_LIGHT += ALBEDO * lit * LIGHT_COLOR * ATTENUATION * 0.76;

		vec3 h = normalize(LIGHT + VIEW);
		float ndh = max(dot(NORMAL, h), 0.0);
		float spec_pow = mix(10.0, 64.0, 1.0 - ROUGHNESS);
		float spec = pow(ndh, spec_pow) * spec_strength * max(ndl, 0.0);
		SPECULAR_LIGHT += LIGHT_COLOR * spec * ATTENUATION;
	} else {
		// Style C: Closer to CK3 Realism — directional studio PBR with deeper shadow contrast
		float diff = max(ndl, 0.0);
		float sss = exp(-pow((ndl - 0.02) * 4.2, 2.0)) * skin_warmth * 0.14;
		vec3 lit = vec3(diff * 0.88) + shadow_tint.rgb * (1.0 - diff) * 0.08 + vec3(0.85, 0.34, 0.18) * sss;
		DIFFUSE_LIGHT += ALBEDO * lit * LIGHT_COLOR * ATTENUATION * 0.82;

		vec3 h = normalize(LIGHT + VIEW);
		float ndh = max(dot(NORMAL, h), 0.0);
		float spec_pow = mix(16.0, 96.0, 1.0 - ROUGHNESS);
		float spec = pow(ndh, spec_pow) * (spec_strength * 1.25) * diff;
		SPECULAR_LIGHT += LIGHT_COLOR * spec * ATTENUATION;
	}
}
