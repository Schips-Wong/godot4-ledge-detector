extends CharacterBody3D

class_name Player

const SPEED = 5.0
const JUMP_VELOCITY = 9

@export var camera: Camera3D
@export var camera_arm: Node3D
@export var camera_arm_pivot: Node3D
@export var state_label: Label
@onready var ledge_detector := $LedgeDetector as LedgeDetector

# Get the gravity from the project settings to be synced with RigidBody nodes.
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
@onready var blockbench_export: Node3D = $skin/blockbench_export

enum {Ground, Air, GrabLedge, Climb, ClimbHalf}
var state := Ground:
	set(v):
		state = v
		state_label.update(state)

func ground_move(delta: float):
	# 核心交互检测逻辑：优先处理边缘抓取和半攀爬动作

	# 1. 边缘抓取检测与处理
	if ledge_detector.can_grab_ledge():
		# 清除垂直速度，准备抓取动作
		self.velocity.y = 0
		# 获取墙面法线向量，用于确定玩家朝向
		var wall_nomal = ledge_detector.get_wall_nomal()
		# 计算抓取位置：
		# - 使用Vector3(1,0,1)过滤掉Y轴影响，只保留水平坐标
		# - 将边缘点向墙面法线方向偏移0.5单位，确保玩家能贴紧边缘
		# - 保持当前Y坐标，避免垂直方向的突然变化
		var grab_pos = Vector3(1, 0, 1) * (ledge_detector.get_ledge_point() + wall_nomal.normalized() * .5) + Vector3.UP * self.global_position.y

		# 创建补间动画实现平滑过渡
		var tw = create_tween()
		# 在0.2秒内转向墙面的反方向（面向边缘）
		tw.tween_property(self, "basis", self.basis.looking_at(-wall_nomal), .2)
		# 并行执行：在0.4秒内平滑移动到抓取位置
		tw.parallel().tween_property(self, "global_position", grab_pos, .4)
		# 切换到抓取边缘状态
		state = GrabLedge
		return  # 成功抓取边缘后，函数提前返回，不再执行后续移动逻辑

	# 2. 半攀爬逻辑：当玩家按下交互键且满足半攀爬条件时触发
	if ledge_detector.can_climb_half() and Input.is_action_pressed("interact"):
		# 计算需要攀爬的高度
		var height = ledge_detector.get_climb_half_point().y - self.global_position.y
		# 定义攀爬路径的三个关键点
		var start = self.position  # 起始点
		var climb_up = start + Vector3.UP * height  # 上升点
		# 向前移动点：上升后再向前移动一段距离（基于碰撞体半径的2倍）
		var climb_forward = climb_up + ($CollisionShape3D.shape as CapsuleShape3D).radius * 2 * (self.basis * Vector3(0, 0, -1)).normalized()

		# 切换到半攀爬状态
		state = ClimbHalf
		# 创建补间动画实现平滑的攀爬动作
		var tw = create_tween()
		# 第一步：用0.2秒时间移动到上升点
		tw.tween_property(self, "position", climb_up, .2)
		# 第二步：用0.2秒时间移动到向前点
		tw.tween_property(self, "position", climb_forward, .2)
		# 动画完成后自动回到地面状态
		tw.tween_callback(func(): state = Ground)
		return  # 成功触发攀爬后，函数提前返回，不再执行后续移动逻辑

	# 3. 常规状态更新：根据是否在地面上更新状态
	state = Ground if self.is_on_floor() else Air

	# 4. 重力应用：如果不在地面上，应用重力
	if not is_on_floor():
		velocity.y -= gravity * delta

	# 5. 跳跃处理：当按下跳跃键且在地面上时触发跳跃
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	# 6. 移动控制：处理玩家的水平移动输入
	# 获取水平输入向量（-1到1之间的值）
	var input_dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	# 将输入向量转换为基于相机朝向的世界空间方向
	var direction := (camera_arm_pivot.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if direction:
		# 如果有有效的移动方向，更新玩家朝向
		self.basis = Basis.looking_at(direction.normalized())
		# 应用移动速度
		velocity.x = direction.x * SPEED
		velocity.z = direction.z * SPEED
	else:
		# 如果没有移动输入，逐渐减速到停止
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.z = move_toward(velocity.z, 0, SPEED)

	# 执行物理移动，应用碰撞检测和滑动效果
	move_and_slide()


# 处理玩家在抓取边缘状态下的移动和交互
func grab_ledge_move(delta: float):
	# 获取水平输入方向（-1表示左，1表示右，0表示无输入）
	var input_x = sign(Input.get_axis("ui_left", "ui_right"))
	# 计算沿边缘移动的速度（比正常速度慢一半）
	var vel_x = input_x * SPEED / 2
	# 获取基于玩家当前朝向的右侧方向向量
	var direction = self.basis * Vector3.RIGHT

	# 如果有水平输入，调整CanMoveRay的位置以进行碰撞检测
	# 这确保了射线比玩家先检测到边缘的边界
	if input_x != 0:
		ledge_detector.set_can_move_ray_pos_x(vel_x * delta * 4)

	# 如果CanMoveRay检测到可以移动，则应用移动速度
	if ledge_detector.can_move(vel_x):
		velocity.x = direction.x * vel_x
		velocity.z = direction.z * vel_x
		move_and_slide()

	# 状态更新逻辑
	# 1. 如果不再满足抓取条件，回到地面状态
	if not ledge_detector.can_grab_ledge():
		state = Ground

	# 2. 跳跃动作：设置向上速度，回到地面状态，并暂时禁用边缘检测器防止误触发
	if Input.is_action_just_pressed("jump"):
		self.velocity.y = JUMP_VELOCITY
		state = Ground
		ledge_detector.disable()
		# 0.2秒后重新启用边缘检测器
		get_tree().create_timer(0.2).timeout.connect(func(): ledge_detector.enable())

	# 3. 取消动作：直接回到地面状态，并暂时禁用边缘检测器
	if Input.is_action_pressed("canncel"):
		state = Ground
		ledge_detector.disable()
		# 0.2秒后重新启用边缘检测器
		get_tree().create_timer(0.2).timeout.connect(func(): ledge_detector.enable())

	# 4. 攀爬动作：
	if Input.is_action_just_pressed("interact"):
		# 首先检查是否可以攀爬
		if not ledge_detector.can_climb(): return

		# 计算攀爬路径的三个关键点
		var start = self.position
		# 攀爬上升点：基于手部位置的Y值向上移动
		var climb_up = self.position + ledge_detector.get_hand_point().y * Vector3.UP
		# 攀爬向前点：上升后再向前移动一段距离（基于碰撞体半径）
		var climb_foward = climb_up + ($CollisionShape3D.shape as CapsuleShape3D).radius * 2 * (self.basis * Vector3(0, 0, -1)).normalized()

		# 切换到攀爬状态
		state = Climb

		# 创建补间动画实现平滑的攀爬动作
		var tw = create_tween()
		# 第一步：用0.4秒时间移动到上升点
		tw.tween_property(self, "position", climb_up, .4)
		# 第二步：用0.4秒时间移动到向前点
		tw.tween_property(self, "position", climb_foward, .4)
		# 动画完成后回到地面状态
		tw.tween_callback(func(): state = Ground)


func _physics_process(delta: float) -> void:
	match state:
		Ground:
			ground_move(delta)
		Air:
			ground_move(delta)
		GrabLedge:
			grab_ledge_move(delta)
