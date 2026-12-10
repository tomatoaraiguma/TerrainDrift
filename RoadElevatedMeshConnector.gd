@tool
class_name RoadConcreteUnderlay
extends Node

enum Mode {
	ALL, ## 全区間に作る
	NOT_FLATTENED, ## Flatten Terrain のチェックが付いていない区間だけ
}

## Road Managerを指定
@export var road_manager: RoadManager
## どの区間に作るか
@export var mode: Mode = Mode.NOT_FLATTENED
## コンクリートの厚み(m)
@export var thickness: float = 3.0
## 路面との隙間(m)。路面とのチラつき防止
@export var gap: float = 0.2
## 道幅に足す余白(m)。片側ぶん
@export var extra_width: float = 0.0
## カーブに沿って分割する間隔(m)
@export var step: float = 1.0
## コンクリートの色
@export var color: Color = Color(0.62, 0.62, 0.6)

@export_tool_button("Generate", "Callable") var generate_action = generate
@export_tool_button("Clear", "Callable") var clear_action = clear_generated

const ROOT_NAME := "ConcreteUnderlay"
const TAG := "[コンクリート] "


func _get_configuration_warnings() -> PackedStringArray:
	var w: PackedStringArray = []
	if not is_instance_valid(road_manager):
		w.append("Road Manager を指定してください")
	return w


func clear_generated() -> void:
	var root := get_node_or_null(ROOT_NAME)
	if root:
		remove_child(root)
		root.queue_free()
		print(TAG + "生成したコンクリートを削除しました")


func generate() -> void:
	print(TAG + "===== 生成開始 (mode=%s) =====" % Mode.keys()[mode])
	if not is_instance_valid(road_manager):
		push_warning("Road Manager を指定してください")
		return

	clear_generated()
	var root := Node3D.new()
	root.name = ROOT_NAME
	add_child(root)
	_set_owner(root)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var made := 0
	var skipped := 0
	for container in road_manager.get_containers():
		var segs: Array = container.get_segments()
		print(TAG + "%s: 区間数 %d" % [container.name, segs.size()])
		for seg in segs:
			if not is_instance_valid(seg) or seg.curve == null:
				skipped += 1
				continue
			if not is_instance_valid(seg.start_point) or not is_instance_valid(seg.end_point):
				skipped += 1
				continue

			if mode == Mode.NOT_FLATTENED and _is_flattened(container, seg):
				print(TAG + "スキップ: %s (flatten_terrain=true)" % seg.name)
				skipped += 1
				continue

			var mesh := _build_slab(seg, mat)
			if mesh == null:
				print(TAG + "スキップ: %s 作成失敗 (道の長さ %.3f)" % [seg.name, seg.curve.get_baked_length()])
				skipped += 1
				continue

			var mi := MeshInstance3D.new()
			mi.name = "Concrete_%s" % seg.name
			mi.mesh = mesh
			root.add_child(mi)
			mi.global_transform = seg.global_transform
			_set_owner(mi)
			made += 1
			print(TAG + "追加: %s 長さ %.1fm 位置 %s" % [seg.name, seg.curve.get_baked_length(), mi.global_position])
	print(TAG + "===== 完了: 追加 %d / スキップ %d =====" % [made, skipped])


func _is_flattened(container: Node, seg: Node) -> bool:
	if not container.flatten_terrain:
		return false
	return seg.start_point.flatten_terrain or seg.end_point.flatten_terrain


func _road_width(p: Node) -> float:
	return (p.gutter_profile.x * 2.0
		+ p.shoulder_width_l
		+ p.shoulder_width_r
		+ p.lane_width * p.lanes.size())


func _build_slab(seg: Node, mat: Material) -> ArrayMesh:
	var curve: Curve3D = seg.curve
	var length := curve.get_baked_length()
	if length <= 0.001:
		return null

	var w0 := _road_width(seg.start_point)
	var w1 := _road_width(seg.end_point)
	var count := maxi(1, ceili(length / maxf(step, 0.1)))

	# 各サンプル位置の断面の4隅: [左上, 右上, 右下, 左下] と、向き(右・上)
	var corners: Array = []
	var rights: Array = []
	var ups: Array = []
	for i in range(count + 1):
		var t := float(i) / float(count)
		var xf: Transform3D = curve.sample_baked_with_rotation(t * length, true, true)
		var b := xf.basis.orthonormalized()
		var r := b.x
		var u := b.y
		var hw := lerpf(w0, w1, t) * 0.5 + extra_width
		var p := xf.origin
		var top := -gap
		var bottom := -thickness
		corners.append([
			p - r * hw + u * top,
			p + r * hw + u * top,
			p + r * hw + u * bottom,
			p - r * hw + u * bottom,
		])
		rights.append(r)
		ups.append(u)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(count):
		var a: Array = corners[i]
		var b2: Array = corners[i + 1]
		var r: Vector3 = rights[i]
		var u: Vector3 = ups[i]
		_quad(st, a[0], b2[0], b2[1], a[1], u)    # 上面
		_quad(st, a[3], a[2], b2[2], b2[3], -u)   # 下面
		_quad(st, a[0], a[3], b2[3], b2[0], -r)   # 左面
		_quad(st, a[1], b2[1], b2[2], a[2], r)    # 右面

	# 両端のフタ
	var first: Array = corners[0]
	var last: Array = corners[count]
	var f0: Vector3 = (rights[0] as Vector3).cross(ups[0])
	_quad(st, first[0], first[1], first[2], first[3], f0)
	var f1: Vector3 = (rights[count] as Vector3).cross(ups[count])
	_quad(st, last[0], last[1], last[2], last[3], -f1)

	st.set_material(mat)
	return st.commit()


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	n = n.normalized()
	for v in [a, b, c, a, c, d]:
		st.set_normal(n)
		st.add_vertex(v)


func _set_owner(n: Node) -> void:
	if Engine.is_editor_hint() and is_inside_tree():
		var r := get_tree().edited_scene_root
		if r:
			n.owner = r
