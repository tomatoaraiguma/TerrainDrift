
shader_type canvas_item;
// ⬇️ 外部のライトや環境光の影響を完全にカットし、エディター通りの色を強制する設定
render_mode unshaded;

// --- インスペクターから調整可能なパラメータ ---
uniform vec4 bg_color : source_color = vec4(0.01, 0.01, 0.02, 1.0);     // 空間のベース（深い闇）
uniform vec4 light_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);     // 逆光の色（完全に純白に固定）
uniform float camera_speed : hint_range(0.05, 1.0) = 0.05;              // カメラの旋回速度
uniform float flare_sharpness : hint_range(10.0, 100.0) = 100.0;         // 十字の光の鋭さ

// 乱数生成（ライトの不規則な配置用）
float hash(float n) {
    return fract(sin(n) * 43758.5453123);
}

// 十字型の鋭い光（スターフレア）を計算
float get_cross_flare(vec2 uv, vec2 center, float size) {
    vec2 d = uv - center;
    float dist = length(d);
    
    // 縦と横の細い光の筋を計算
    float h_ray = smoothstep(0.01 * size, 0.0, abs(d.y)) * smoothstep(size, 0.0, abs(d.x));
    float v_ray = smoothstep(0.01 * size, 0.0, abs(d.x)) * step(0.0, size - abs(d.y)) * smoothstep(size, 0.0, abs(d.y));
    
    // 中心部の輝き
    float core = smoothstep(0.05 * size, 0.0, dist);
    
    return clamp(h_ray + v_ray + core, 0.0, 1.0);
}

// ボカした大きな明るい光（ボケ/グロー）を計算
float get_blur_glow(vec2 uv, vec2 center, float size) {
    float dist = length(uv - center);
    return (0.04 * size) / (dist + 0.04);
}

void fragment() {
    vec2 uv = UV;
    
    // 長時間実行したときの数値エラーを防ぐため、TIMEを一定周期でラップ
    float safe_time = mod(TIME, 100.0);
    
    // 1. カメラの動きをシミュレート
    vec2 cam_offset = vec2(
        sin(safe_time * camera_speed) * 0.4 + cos(safe_time * camera_speed * 0.6) * 0.2,
        cos(safe_time * camera_speed * 0.8) * 0.15
    );
    
    float total_intensity = 0.0;
    
    // 2. 5つの光源を空間に配置
    for (float i = 1.0; i <= 5.0; i++) {
        float rand_val = hash(i * 15.63);
        float rand_val2 = hash(i * 42.81);
        
        // 奥行きの表現（視差効果）
        vec2 light_pos = vec2(
            rand_val * 1.2 - 0.1,
            rand_val2 * 0.6 + 0.1
        );
        light_pos += cam_offset * (0.3 + i * 0.25);
        
        // 強さとサイズを設定
        float base_intensity = 0.3 + rand_val * 0.5; // 白飛びしすぎないよう強度を少しマイルドに調整
        float size_cross = 0.2 + rand_val2 * 0.3;
        float size_glow = 0.5 + rand_val * 0.7;
        
        // ライトの明滅ゆらぎ
        float flicker = 0.8 + 0.2 * sin(safe_time * (1.0 + rand_val * 3.0) + i);
        
        float cross = get_cross_flare(uv, light_pos, size_cross);
        float glow = get_blur_glow(uv, light_pos, size_glow);
        
        total_intensity += (cross * 1.2 + glow) * base_intensity * flicker;
    }
    
    // 3. 画面全体の合成（白飛びによる変色を防ぐためclampを追加）
    total_intensity = clamp(total_intensity, 0.0, 3.0);
    
    vec4 final_color = bg_color;
    final_color.rgb += light_color.rgb * total_intensity;
    
    // 空気中の微細なチリ（光線が当たっている場所だけ白く光る）
    vec2 dust_uv = uv * 200.0 + cam_offset * 50.0;
    float dust = fract(sin(dot(floor(dust_uv), vec2(12.9898, 78.233))) * 43758.5453);
    if (dust > 0.98) {
        final_color.rgb += light_color.rgb * dust * 0.1 * clamp(total_intensity, 0.0, 1.0);
    }
    
    // ビネット効果（四隅を暗く引き締める）
    float vignette = smoothstep(1.0, 0.4, length(uv - vec2(0.5)));
    final_color.rgb *= mix(0.5, 1.0, vignette);
    
    // 最終出力の安全クランプ
    final_color.rgb = clamp(final_color.rgb, vec3(0.0), vec3(1.0));
    
    COLOR = final_color;
}
