extends SceneTree

## Attaches the HUD to a real scene tree so _ready runs, and opens the inventory.
## Usage: godot --headless --path . -s res://tests/runtime_ui.gd

const HUD_SCENE: String = "res://scenes/ui/hud.tscn"


func _init() -> void:
	var packed := load(HUD_SCENE) as PackedScene
	if packed == null:
		printerr("Failed to load HUD")
		quit(1)
		return

	var hud := packed.instantiate()
	root.add_child(hud)

	await process_frame
	await process_frame

	print("HUD node: ", hud.get_class(), " children: ", hud.get_child_count())

	var inv := hud.find_child("InventoryMenu", true, false)
	print("InventoryMenu found: ", inv != null)
	if inv and inv.has_method("open_menu"):
		inv.call("open_menu")
		await process_frame
		print("Inventory opened: ", inv.visible)
		inv.call("close_menu")

	hud.call("show_prompt", "Test", "E")
	hud.call("show_toast", "TEST", "Title", "Text")
	await process_frame
	print("Prompt and toast without errors")

	var pause := hud.find_child("PauseMenu", true, false)
	print("PauseMenu found: ", pause != null)

	quit(0)
