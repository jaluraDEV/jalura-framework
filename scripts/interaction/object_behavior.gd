@tool
class_name ObjectBehavior
extends Node

## Base class for modular behaviors of an InteractiveObject.
## Behaviors define what can be done with an object (e.g., Read, Open, Shake).

signal state_changed

var hub: Node # Type InteractiveObject (resolved dynamically)

func _ready() -> void:
	_resolve_hub()

func _resolve_hub() -> void:
	if not hub:
		var p := get_parent()
		while p:
			if p.has_method("emit_object_event") or p is InteractiveObject:
				hub = p
				break
			p = p.get_parent()

## Executes the interaction. Returns true if the interaction was handled successfully.
func interact(_player: Node) -> bool:
	return false

## Checks whether this behavior can currently interact with the player.
func can_interact(_player: Node) -> bool:
	return true

## The verb for the interaction prompt (e.g., "Read", "Open", "Pull").
func get_prompt() -> String:
	return ""

## Higher priority wins when multiple behaviors return can_interact == true.
func get_priority() -> int:
	return 0

## Saves the current state of the behavior (e.g., "is_open", "has_read").
func get_save_state() -> Dictionary:
	return {}

## Restores the saved state.
func load_save_state(_state: Dictionary) -> void:
	pass

## Notifies the hub about a state change so the prompt is updated immediately.
func notify_state_changed() -> void:
	state_changed.emit()
	if hub and hub.has_method("refresh_prompt"):
		hub.call("refresh_prompt")

func _get_configuration_warnings() -> PackedStringArray:
	var warnings := PackedStringArray()
	_resolve_hub()
	if not hub:
		warnings.append("ObjectBehavior requires a parent InteractiveObject (Hub).")
	return warnings
