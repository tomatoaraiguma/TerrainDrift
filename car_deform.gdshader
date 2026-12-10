shader_type spatial;

// ===== 板金シェルのノード情報（car.gd から設定）=====
// node_tex は 横=ノード番号 / 縦4行
//   行0: RGB = ノードの変位(車ローカル, m)  A = 塗装の傷の度合い(0〜1)
//   行1〜3: 法線を変形後の向きに直す行列の列ベクトル
uniform sampler2D node_tex : filter_nearest, repeat_disable;
uniform mat4 car_world;
uniform mat4 car_inv_world;
uniform vec3 crush_origin = vec3(0.0);   // car.gd から設定される（今は未使用）

// ===== リアルさの調整 =====
uniform float crumple = 0.03;           // 傷が最大のところの細かいシワの深さ(m)。大きいと泡っぽくなる
uniform float crumple_scale = 0.8;      // シワの細かさ（大きいほど細かい）
uniform vec4 scuff_color : source_color = vec4(0.42, 0.40, 0.38, 1.0);  // 塗装が剥がれた地金の色
uniform float scuff_amount = 0.55;      // 塗装の剥がれ具合の最大値（1.0で完全に地金色）

// ===== 元マテリアルから引き継ぐ見た目（car.gd が設定）=====
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform vec4 albedo_color : source_color = vec4(1.0);
uniform bool use_texture = false;
uniform float roughness = 0.0;
uniform float metallic = 1.0;

varying float v_dmg;
varying vec3 v_car_pos;

// 位置だけで決まる、不規則さ
float wave(vec3 p) {
	return sin(p.x * 21.0 + sin(p.y * 13.0))
		 * sin(p.y * 17.0 + 1.3 + sin(p.z * 11.0))
		 * sin(p.z * 19.0 + 2.1 + sin(p.x * 9.0));
}

void vertex() {
	// CUSTOM0 = 影響する4ノードの番号 / CUSTOM1 = その重み（合計1）
	vec4 ids = CUSTOM0;
	vec4 ws = CUSTOM1;
	float wsum = ws.x + ws.y + ws.z + ws.w;

	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 cp = (car_inv_world * vec4(world_pos, 1.0)).xyz;
	v_car_pos = cp;
	v_dmg = 0.0;

	if (wsum > 0.001) {
		vec3 off = vec3(0.0);
		float dmg = 0.0;
		vec3 g0 = vec3(0.0);
		vec3 g1 = vec3(0.0);
		vec3 g2 = vec3(0.0);
		for (int k = 0; k < 4; k++) {
			float w = ws[k];
			if (w <= 0.0) {
				continue;
			}
			int i = int(ids[k] + 0.5);
			vec4 t0 = texelFetch(node_tex, ivec2(i, 0), 0);
			off += w * t0.xyz;
			dmg += w * t0.a;
			g0 += w * texelFetch(node_tex, ivec2(i, 1), 0).xyz;
			g1 += w * texelFetch(node_tex, ivec2(i, 2), 0).xyz;
			g2 += w * texelFetch(node_tex, ivec2(i, 3), 0).xyz;
		}
		v_dmg = dmg;

		vec3 n_world = normalize(mat3(MODEL_MATRIX) * NORMAL);
		vec3 n_car = normalize(mat3(car_inv_world) * n_world);

		// --- 板の傾きの変化を反映した法線 ---
		vec3 n_car2 = mat3(g0, g1, g2) * n_car;
		n_car2 = length(n_car2) > 0.0001 ? normalize(n_car2) : n_car;

		// --- 傷が強い所だけに出る、ごく浅い不規則なシワ ---
		float amp = crumple * smoothstep(0.35, 1.0, dmg);
		off += n_car2 * (amp * wave(cp * crumple_scale));

		// --- 位置・法線をメッシュ空間へ ---
		vec3 world_offset = (car_world * vec4(off, 0.0)).xyz;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * world_offset;
		vec3 n_world2 = normalize(mat3(car_world) * n_car2);
		NORMAL = normalize(transpose(mat3(MODEL_MATRIX)) * n_world2);
	}
}

void fragment() {
	vec3 col = albedo_color.rgb;
	if (use_texture) {
		col *= texture(albedo_tex, UV).rgb;
	}

	// 傷の度合い（実際に動いた距離＋壁に擦られた量）から、塗装剥がれを計算
	float dmg = clamp(v_dmg, 0.0, 1.0);
	float n = wave(v_car_pos * 2.7) * 0.5 + 0.5;
	float scuff = smoothstep(0.35, 0.95, dmg + (n - 0.5) * 0.4);

	ALBEDO = mix(col, scuff_color.rgb, scuff * scuff_amount);
	ROUGHNESS = mix(roughness, 0.7, scuff);
	METALLIC = mix(metallic, 0.6, scuff);
	AO = 1.0 - dmg * 0.15;
}