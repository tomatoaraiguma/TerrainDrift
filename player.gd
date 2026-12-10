extends VehicleBody3D

@export_group("car control")
@export var MAX_STEER = 0.5
@export var ENGINE_POWOR = 5000
@export var BRAKE_POWER = 25
@export var HANDBRAKE_POWER = 120

# タイヤノードへの参照
@onready var wheel_bl = $BackLeft
@onready var wheel_br = $BackRight
@onready var wheel_fl: = $FrontLeft
@onready var wheel_fr: = $FrontRight

# UIへの参照
@onready var speed_label = $CanvasLayer/SpeedLabel
@onready var distance_label = $CanvasLayer/DistanceLabel # 走行距離ラベル

# 💡 ノード参照

# タイヤ痕の設定
var skid_mark_scene = preload("res://SkidMark.tscn")
var current_skid_bl: MeshInstance3D = null
var current_skid_br: MeshInstance3D = null
const DRIFT_THRESHOLD = 0.6

# --- [走行距離・セーブ用の設定] ---
var total_distance: float = 0.0
const SAVE_PATH = "user://save_data.cfg" # パソコン内部の保存先パス

# --- [リセット用の変数] ---
var initial_transform: Transform3D 

func _ready() -> void:
	initial_transform = global_transform 
	# 💡 ゲーム起動時にパソコンから過去の走行距離を読み込む
	load_distance()

# 💡 ゲーム終了時（ノードが消える時）に自動で距離を保存する
func _exit_tree() -> void:
	save_distance()

func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("reset_key"):
		reset_vehicle()
		
	# --- [走行距離の計算処理] ---
	# フレームごとの移動距離（速度 × 時間）を足していく
	var frame_distance = linear_velocity.length() * delta
	total_distance += frame_distance

func reset_vehicle() -> void:
	var target_position = global_transform.origin + Vector3(0, 1.0, 0)
	
	PhysicsServer3D.body_set_state(
		get_rid(),
		PhysicsServer3D.BODY_STATE_TRANSFORM,
		Transform3D(Basis.IDENTITY, target_position)
	)
	
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	
	steering = 0.0
	engine_force = 0.0
	brake = 0.0
	
	current_skid_bl = null
	current_skid_br = null
	
	# 💡 リセットボタンを押したタイミングでも念のためデータを保存
	save_distance()

func _process(delta: float) -> void:
	var forward_speed = global_transform.basis.z.dot(linear_velocity) * 3.6
	var speed_factor = clamp(1.0 - (abs(forward_speed) / 200.0), 0.3, 1.0)
	var current_max_steer = MAX_STEER * speed_factor
	steering = move_toward(steering, Input.get_axis("ui_right" , "ui_left") * current_max_steer, delta * 2.5)
	
	var input_forward = Input.get_axis("ui_down", "ui_up")
	engine_force = 0.0
	brake = 0.0
	
	if input_forward > 0:
		if forward_speed < -2.0: brake = BRAKE_POWER
		else: engine_force = input_forward * ENGINE_POWOR
	elif input_forward < 0:
		if forward_speed > 2.0: brake = BRAKE_POWER
		else: engine_force = input_forward * (ENGINE_POWOR * 0.5)
			
	if Input.is_action_pressed("ui_select"):
		brake = HANDBRAKE_POWER
		var current_grip = 0.1
		if wheel_bl: wheel_bl.wheel_friction_slip = current_grip
		if wheel_br: wheel_br.wheel_friction_slip = current_grip
	else:
		var current_grip = 4
		if wheel_bl: wheel_bl.wheel_friction_slip = current_grip
		if wheel_br: wheel_br.wheel_friction_slip = current_grip
		
	update_skid_mark(wheel_bl, current_skid_bl, func(new_skid): current_skid_bl = new_skid)
	update_skid_mark(wheel_br, current_skid_br, func(new_skid): current_skid_br = new_skid)
	
	# --- [速度表示の処理] ---
	var current_speed_kmh = linear_velocity.length() * 3.6
	speed_label.text = str(floor(current_speed_kmh)) + " km/h"
	
	# --- [走行距離の表示処理] ---
	var total_km = total_distance / 1000.0
	distance_label.text = str(snapped(total_km, 0.01)) + " km"

func update_skid_mark(wheel: VehicleWheel3D, current_skid: MeshInstance3D, set_current_skid: Callable):
	if wheel.is_in_contact() and wheel.get_skidinfo() < DRIFT_THRESHOLD:
		var spawn_pos = wheel.global_position
		spawn_pos.y += -0.3
		
		if current_skid == null:
			var new_skid = skid_mark_scene.instantiate()
			get_tree().root.add_child(new_skid)
			set_current_skid.call(new_skid)
			new_skid.add_point(spawn_pos)
		else:
			current_skid.add_point(spawn_pos)
	else:
		if current_skid != null:
			set_current_skid.call(null)

# 💡 【新規追加】パソコン内部に距離を書き込む関数
func save_distance() -> void:
	var config = ConfigFile.new()
	config.set_value("PlayerData", "total_distance", total_distance)
	config.save(SAVE_PATH)

# 💡 【新規追加】パソコン内部から距離を読み込む関数
func load_distance() -> void:
	var config = ConfigFile.new()
	var error = config.load(SAVE_PATH)
	
	# セーブファイルが存在する場合のみ読み込む
	if error == OK:
		total_distance = config.get_value("PlayerData", "total_distance", 0.0)
