// SPDX-License-Identifier: LicenseRef-MITNC-1.1
shader_type canvas_item;

// 1:1 复刻原版《蔚蓝》Celeste.SpotlightWipe 黑屏圆形聚光灯聚焦遮罩着色器
// 支持严格等比正圆、聚焦人物屏幕坐标动态跟随、极细锐利抗锯齿边缘！
uniform vec2 focus_uv = vec2(0.5, 0.5);
uniform float radius = 1.5;      // 归一化半径（基于画面高度；>= 1.35 时完全无遮罩）
uniform float aspect = 1.77778;  // 1280 / 720
uniform float active = 0.0;      // 0.0 = 禁用, 1.0 = 启用

void fragment() {
	if (active < 0.001 || radius >= 1.45) {
		COLOR = vec4(0.0, 0.0, 0.0, 0.0);
	} else {
		vec2 d = UV - focus_uv;
		d.x *= aspect;
		float dist = length(d);
		// 原版 Celeste SpotlightWipe 为锐利黑幕正圆（仅 2px 抗锯齿微柔边，绝非模糊暗角！）
		float edge = 0.0035;
		float mask = smoothstep(radius - edge, radius + edge, dist);
		COLOR = vec4(0.0, 0.0, 0.0, mask * active);
	}
}
