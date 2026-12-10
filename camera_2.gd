extends Camera3D

@export var target: VehicleBody3D
@export var follow_speed: float = 1.0 # 追従の滑らかさ（数字を小さくすると、よりフワッと遅れてついてきます）

var initial_offset: Vector3

func _ready() -> void:
	# 2つ上の親（VehicleBody3D）を自動取得
	if not target:
		target = get_parent().get_parent() as VehicleBody3D
	
	# 開始時の「車からみたカメラの相対的な位置」を記憶する
	if is_instance_valid(target):
		initial_offset = target.global_transform.affine_inverse() * global_position

func _physics_process(delta: float) -> void:
	# 自分がアクティブ（現在画面に映っているカメラ）でなければ処理しない
	if not current:
		return

	if not is_instance_valid(target):
		target = get_parent().get_parent() as VehicleBody3D
		if not is_instance_valid(target):
			return

	# 1. 車の動きに合わせた「あるべきカメラの目標位置」を計算
	var target_pos = target.global_transform * initial_offset

	# 2. 【ここが重要】現在の位置から目標位置へ lerp（線形補間）で滑らかに近づける
	global_position = global_position.lerp(target_pos, follow_speed * delta)

	# 3. 車の前方を滑らかに見るようにする
	# 車の少し前方のポイントを計算して、そこを向く
	var look_target = target.global_position + (target.global_transform.basis.z * 10.0)
	
	# 視点もガタつかないようにしたい場合は、一瞬で look_at するか、
	# あるいはカメラの向き自体を車に固定したいなら look_at を外して親にそのまま追従させます
	look_at(look_target, Vector3.UP)
