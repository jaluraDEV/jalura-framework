@tool
class_name SpawnPoint
extends Marker3D

## Represents an entrance or spawn point for Barnaby in a scene.
## Convention: name spawn_id after origin (e.g. 'von_hafen', 'von_dorfplatz', 'von_garten').
## The orientation (Rotation.y) determines Barnaby's facing direction upon spawning.

@export var spawn_id: StringName = &"":
	set(val):
		spawn_id = val
		update_configuration_warnings()

@export var is_default: bool = false:
	set(val):
		is_default = val
		update_configuration_warnings()

func _ready() -> void:
	add_to_group("spawn_points")

func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	if spawn_id.is_empty() and not is_default:
		warnings.append("This SpawnPoint has no 'spawn_id' and is not marked as 'is_default'. It cannot be targeted by exits.")
	return warnings
