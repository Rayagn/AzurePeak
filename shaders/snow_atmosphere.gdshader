// SPDX-License-Identifier: LicenseRef-MITNC-1.1
shader_type canvas_item;

// 高海拔雪山氛围层：轻柔流动山谷冷雾 + 电影级微暗角（绝不压暗前景视线！）
uniform float wind_speed = -0.05;
uniform vec4 mist_color : source_color = vec4(0.58, 0.78, 0.98, 0.09);
uniform float vignette_strength = 0.28;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float smooth_noise(vec2 uv) {
	vec2 i = floor(uv);
	vec2 f = fract(uv);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 uv = UV;
	// 下半屏轻柔流动冷雾
	float n1 = smooth_noise(vec2(uv.x * 4.5 + TIME * wind_speed, uv.y * 3.0));
	float n2 = smooth_noise(vec2(uv.x * 8.0 + TIME * wind_speed * 1.7 + 3.1, uv.y * 5.0));
	float mist = (n1 * 0.65 + n2 * 0.35) * smoothstep(0.42, 1.0, uv.y);

	// 电影级微暗角
	float dist = length((uv - vec2(0.5)) * vec2(1.15, 1.0));
	float vig = smoothstep(0.45, 0.88, dist) * vignette_strength;

	vec3 col = mix(mist_color.rgb, vec3(0.02, 0.03, 0.07), vig / max(0.001, vig + mist * mist_color.a));
	float alpha = clamp(mist * mist_color.a + vig, 0.0, 0.52);
	COLOR = vec4(col, alpha);
}
