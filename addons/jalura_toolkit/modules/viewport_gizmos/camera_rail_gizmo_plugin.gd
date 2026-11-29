@tool
class_name CameraRailGizmoPlugin
extends EditorNode3DGizmoPlugin

## 3D Viewport Gizmo Plugin for DioramaCamera3D.
## Draws interactive rails, movement bounds,
## and sightlines for level designers in the Godot 3D editor.

const DioramaCamera3D = preload("res://scripts/camera/diorama_camera_3d.gd")

func _init() -> void:
	# Cyan for the camera rail
	create_material("camera_rail", Color(0.2, 0.85, 1.0, 0.9), false, true)
	# Yellow / amber for movement bounds
	create_material("camera_bounds", Color(1.0, 0.75, 0.2, 0.6), false, true)
	# Green for target focus line
	create_material("camera_target_line", Color(0.3, 1.0, 0.5, 0.7), false, true)

func _get_gizmo_name() -> String:
	return "Diorama Camera Rail & Bounds"

func _has_gizmo(for_node_3d: Node3D) -> bool:
	return for_node_3d is DioramaCamera3D

func _redraw(gizmo: EditorNode3DGizmo) -> void:
	gizmo.clear()
	var cam := gizmo.get_node_3d() as DioramaCamera3D
	if not cam:
		return

	# Draw only when diorama mode is active
	if "camera_mode" in cam and cam.camera_mode == DioramaCamera3D.Mode.FREE_360_ORBIT:
		return

	var mat_rail := get_material("camera_rail", gizmo)
	var mat_bounds := get_material("camera_bounds", gizmo)
	var mat_target := get_material("camera_target_line", gizmo)

	var pan_left: float = cam.max_pan_left if "max_pan_left" in cam else 3.0
	var pan_right: float = cam.max_pan_right if "max_pan_right" in cam else 3.0
	var pan_up: float = cam.max_pan_up if "max_pan_up" in cam else 1.5
	var pan_down: float = cam.max_pan_down if "max_pan_down" in cam else 1.0

	# 1. Main movement rail (X-axis in local camera space)
	var rail_lines: PackedVector3Array = PackedVector3Array([
		Vector3(-pan_left, 0, 0),
		Vector3(pan_right, 0, 0),
		# Left end marker
		Vector3(-pan_left, -0.4, 0),
		Vector3(-pan_left, 0.4, 0),
		# Right end marker
		Vector3(pan_right, -0.4, 0),
		Vector3(pan_right, 0.4, 0),
		# Center marker (start position)
		Vector3(0, -0.2, 0),
		Vector3(0, 0.2, 0)
	])
	gizmo.add_lines(rail_lines, mat_rail, false)

	# 2. Bounding box (rectangle for X / Y movement)
	var box_lines: PackedVector3Array = PackedVector3Array([
		# Top
		Vector3(-pan_left, pan_up, 0), Vector3(pan_right, pan_up, 0),
		# Bottom
		Vector3(-pan_left, -pan_down, 0), Vector3(pan_right, -pan_down, 0),
		# Left
		Vector3(-pan_left, -pan_down, 0), Vector3(-pan_left, pan_up, 0),
		# Right
		Vector3(pan_right, -pan_down, 0), Vector3(pan_right, pan_up, 0)
	])
	gizmo.add_lines(box_lines, mat_bounds, false)

	# 3. Forward focus line (in camera viewing direction)
	var forward_lines: PackedVector3Array = PackedVector3Array([
		Vector3.ZERO,
		Vector3(0, 0, -6.0)
	])
	gizmo.add_lines(forward_lines, mat_target, false)
