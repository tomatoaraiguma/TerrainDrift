shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

// 明度の段階数。低いほど「塗り」がはっきりします（おすすめは 3.0 〜 6.0）
uniform float v_levels : hint_range(2.0, 20.0) = 10.0;

vec3 rgb2hsv(vec3 c) {
    float max_val = max(max(c.r, c.g), c.b);
    float min_val = min(min(c.r, c.g), c.b);
    float diff = max_val - min_val;
    float h = 0.0;
    if (diff > 0.0) {
        if (max_val == c.r) h = (c.g - c.b) / diff + (c.g < c.b ? 6.0 : 0.0);
        else if (max_val == c.g) h = (c.b - c.r) / diff + 2.0;
        else h = (c.r - c.g) / diff + 4.0;
        h /= 6.0;
    }
    return vec3(h, (max_val == 0.0) ? 0.0 : diff / max_val, max_val);
}

vec3 hsv2rgb(vec3 c) {
    vec3 rgb = clamp(abs(mod(c.x * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0);
    return mix(vec3(c.z), rgb * c.z, c.y);
}

void fragment() {
	vec4 screen_color = texture(screen_texture, SCREEN_UV);
	
	// 1. RGBからHSVへ変換
	vec3 hsv = rgb2hsv(screen_color.rgb);

	// 2. 明度(V)のみを量子化
	// 0.0001を足して計算誤差による色の飛びを防止
	hsv.z = floor(hsv.z * v_levels + 0.0001) / v_levels;

	// 3. HSVからRGBへ戻す
	vec3 final_rgb = hsv2rgb(hsv);

	COLOR = vec4(final_rgb, screen_color.a);
}
