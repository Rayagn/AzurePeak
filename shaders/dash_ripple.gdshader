// SPDX-License-Identifier: LicenseRef-MITNC-1.1
shader_type canvas_item;

// 原版《蔚蓝》标志性冲刺屏幕空间水波纹扭曲 + 细微 RGB 色散 Shader！
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 center = vec2(0.5, 0.5);
uniform float radius = 0.0;
uniform float strength = 0.0;
uniform float thickness = 0.055;
uniform float aspect = 1.7777778;

void fragment() {
	if (strength <= 0.0005) {
		COLOR = texture(screen_texture, SCREEN_UV);
	} else {
		vec2 delta = SCREEN_UV - center;
		vec2 scaled = vec2(delta.x * aspect, delta.y);
		float dist = length(scaled);
		float band = 1.0 - smoothstep(0.0, thickness, abs(dist - radius));
		float wave = sin((dist - radius) * 48.0) * band * strength;
		vec2 dir = dist > 0.0001 ? normalize(delta) : vec2(0.0);

		vec2 uv_r = clamp(SCREEN_UV - dir * wave * 1.25, vec2(0.0), vec2(1.0));
		vec2 uv_g = clamp(SCREEN_UV - dir * wave * 1.00, vec2(0.0), vec2(1.0));
		vec2 uv_b = clamp(SCREEN_UV - dir * wave * 0.75, vec2(0.0), vec2(1.0));

		float r = texture(screen_texture, uv_r).r;
		float g = texture(screen_texture, uv_g).g;
		float b = texture(screen_texture, uv_b).b;
		float ring_glow = band * strength * 5.0;
		COLOR = vec4(vec3(r, g, b) + vec3(0.45, 0.85, 1.0) * ring_glow, 1.0);
	}
}
