@tool
class_name ObjReadable
extends InteractiveObject

## Template for readable and inspectable objects (ObjReadable / beds, consoles, shelves, signs, boards).
## Exposes important behavior settings directly on the root node in the Inspector,
## so they can be edited without expanding child nodes.
## Forwards title, lines, and prompt text to the child ReadableBehavior.

@export_group("Text & Dialogue")
@export var title: String = "Inspect":
	set(val):
		title = val
		_sync_readable_properties()

@export_multiline var lines: Array[String] = ["There is nothing special to see here."]:
	set(val):
		var typed_lines: Array[String] = []
		for item in val:
			typed_lines.append(str(item))
		lines = typed_lines
		_sync_readable_properties()

@export_group("Interaction")
@export var prompt_text: String = "Inspect":
	set(val):
		prompt_text = val
		_sync_readable_properties()

func _ready() -> void:
	lines = lines.duplicate()
	super._ready()
	_sync_readable_properties()

func _sync_readable_properties() -> void:
	var readable := find_child("ReadableBehavior", false, false) as ReadableBehavior
	if readable:
		readable.title = title
		readable.lines = lines.duplicate()
		readable.prompt_text = prompt_text
		refresh_prompt()
