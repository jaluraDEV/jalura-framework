extends SceneTree

## Checks whether the Player enters the scene tree and has animations.
## Usage: godot --headless --path . -s res://tests/inspect_player.gd

const SCENE: String = "res://tests/player_runtime.tscn"


func _init() -> void:
	var packed := load(SCENE) as PackedScene
	if packed == null:
		printerr("Failed to load scene")
		quit(1)
		return

	var instance := packed.instantiate()
	root.add_child(instance)

	await process_frame
	await process_frame
	await physics_frame
	await physics_frame

	var player := instance.get_node_or_null("Player")
	if player == null:
		printerr("No Player node found")
		quit(1)
		return

	print("Player class: ", player.get_class(), " / Script: ", player.get_script().resource_path if player.get_script() else "-")
	print("Position after 2 physics frames: ", player.global_position)
	print("Children: ", player.get_children().map(func(c): return c.name))

	var anim := player.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if anim == null:
		printerr("No AnimationPlayer found")
		quit(1)
		return

	var names := anim.get_animation_list()
	print("Animations: ", names.size())
	for n in names.slice(0, 10):
		print("  - ", n)

	quit(0)
