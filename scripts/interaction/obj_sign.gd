@tool
class_name ObjSign
extends InteractiveObject

## Template for signposts.
## Exposes important behavior settings directly on the root node in the Inspector,
## so they can be edited without "Editable Children".
## Forwards title, lines, and prompt text to the child ReadableBehavior.

@export_group("Sign Content")
@export var title: String = "Signpost":
	set(val):
		title = val
		_sync_readable_properties()

@export_multiline var lines: Array[String] = ["There is an important notice here."]:
	set(val):
		var typed_lines: Array[String] = []
		for item in val:
			typed_lines.append(str(item))
		lines = typed_lines
		_sync_readable_properties()

@export_group("Sign Interaction")
@export var prompt_text: String = "Read":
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
