class_name ObjectTrigger
extends Resource

## Data resource for triggers on world objects.
## IMPORTANT: ObjectTrigger is stateless! Execution state (e.g., 'once')
## is stored exclusively in the InteractiveObject hub of each instance.

@export var trigger_id: String = "" ## Optional identifier for savegame tracking (if empty, index is used)
@export_enum("read", "opened", "closed", "emptied", "picked_up", "shaken", "depleted", "inventory_full", "pushed", "pulled", "activated", "deactivated", "toggled", "talked", "unlocked", "unlock_failed", "wobbled", "custom") var event: String = "read"
@export var custom_event_name: StringName = &"" ## Only effective when 'custom' is selected above
@export var conditions: Array[QuestCondition] = [] ## Conditions (e.g., ItemCondition, FlagCondition)
@export var actions: Array[ReactionAction] = [] ## Reactions to execute
@export var once: bool = false ## May only be triggered once per savegame

func get_effective_event_name() -> StringName:
	if event == "custom" and not custom_event_name.is_empty():
		return custom_event_name
	return StringName(event)
