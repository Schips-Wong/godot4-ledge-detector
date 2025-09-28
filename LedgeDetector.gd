extends Node3D
class_name LedgeDetector

func _ready() -> void:
	print($FloorRayInvert.position) # Before Change
	$FloorRayInvert.target_position.y = $FloorRay.target_position.y * -1.0
	$FloorRayInvert.position = $FloorRay.position
	$FloorRayInvert.position.y =  $FloorRay.position.y - $FloorRayInvert.target_position.y
	print($FloorRayInvert.position) # After Change

func enable():
	$UpRay.enabled = true
	$DownRay.enabled = true
	$FloorRay.enabled = true

func disable():
	$UpRay.enabled = false
	$DownRay.enabled = false
	$FloorRay.enabled = false

# 检查是否可以抓取边缘
func can_grab_ledge():
	# 第一步：检查三个关键射线的碰撞状态
	# - UpRay（从头顶向前射出）不碰撞：确保玩家头顶有足够空间
	# - DownRay（从眼睛向前射出）碰撞：检测到前方有可抓取的边缘
	# - FloorRay（前上方垂直向下射出）碰撞：检测到有可落脚的平面
	var is_coliding = (not $UpRay.is_colliding()) and $DownRay.is_colliding() and $FloorRay.is_colliding()

	# 如果不满足上述条件，说明不能抓取边缘
	if not is_coliding:
		return false

	# 第二步：确保DownRay和FloorRay碰撞到同一个物体
	# 这是为了确保玩家正在检测的是同一个边缘结构
	var is_same_body = $DownRay.get_collider() == $FloorRay.get_collider()

	# 只有同时满足碰撞条件且碰撞到同一物体时，才返回true表示可以抓取边缘
	return is_same_body

# 计算并返回边缘的精确位置
func get_ledge_point():
	# 获取DownRay的碰撞点（从眼睛向前射出的射线）
	# 这个点提供了边缘的水平位置信息（x和z坐标）
	var h = $DownRay.get_collision_point()

	# 获取FloorRay的碰撞点（前上方垂直向下射出的射线）
	# 这个点提供了边缘的垂直位置信息（y坐标）
	var v = $FloorRay.get_collision_point()

	# 创建并返回一个组合向量：
	# - 水平位置（x和z）来自DownRay碰撞点，确保玩家能抓住边缘
	# - 垂直位置（y）来自FloorRay碰撞点，确保玩家能站在边缘上
	return Vector3(h.x, v.y, h.z)

func get_wall_nomal() -> Vector3:
	return $DownRay.get_collision_normal()

func can_move(x_axis_value: float):
	return $CanMoveRay.is_colliding()

func can_climb():
	if $CanClimbRay.is_colliding():
		if $FloorRayInvert.get_collider():
			var is_same_body = ($CanClimbRay.get_collider() == $FloorRayInvert.get_collider())
			return is_same_body
		return true
	return false
	#return $CanClimbRay.is_colliding()

func can_climb_half():
	return $CanClimbHalfRay.is_colliding()

func get_climb_half_point():
	return $CanClimbHalfRay.get_collision_point()

func set_can_move_ray_pos_x(x):
	$CanMoveRay.position.x = x

func get_hand_point():
	return $HandPoint.position
