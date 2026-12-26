// SPDX-License-Identifier: LicenseRef-MITNC-1.1
shader_type canvas_item;

// 移植自官方 EXOK/Celeste64 Source/Screenwipes/AngledWipe.cs（MIT 许可）GPU 着色器！
// 6 条错落交错的斜切锯齿黑幕自左向右凌厉扫过全屏
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float wipe_in = 0.0; // 0.0 = 合拢覆盖全屏, 1.0 = 继续向右揭幕露出新画面
uniform float rows = 6.0;
uniform float angle_size = 0.075;
uniform vec4 wipe_color : source_color = vec4(0.027, 0.035, 0.071, 1.0);

void fragment() {
	if (progress <= 0.0005 && wipe_in < 0.5) {
		COLOR = vec4(0.0);
	} else if (progress >= 0.9995 && wipe_in > 0.5) {
		COLOR = vec4(0.0);
	} else {
		float row_idx = clamp(floor(UV.y * rows), 0.0, rows - 1.0);
		float local_y = fract(UV.y * rows);
		float delay = 0.32 * (row_idx / rows);
		float p = clamp((progress - delay) / (1.0 - 0.32), 0.0, 1.0);
		float eased = (p < 0.5) ? (2.0 * p * p) : (1.0 - pow(-2.0 * p + 2.0, 2.0) * 0.5);

		float edge_x = eased * (1.0 + angle_size * 2.0) - angle_size;
		float slanted_x = edge_x + (1.0 - local_y) * angle_size;

		float mask = 0.0;
		if (wipe_in < 0.5) {
			mask = step(UV.x, slanted_x);
		} else {
			mask = step(slanted_x, UV.x);
		}
		COLOR = vec4(wipe_color.rgb, wipe_color.a * mask);
	}
}
