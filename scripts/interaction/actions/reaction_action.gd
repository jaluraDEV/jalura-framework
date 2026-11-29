class_name ReactionAction
extends Resource

## Base class for modular reactions (actions) executed by ObjectTrigger.
## Parameter ctx contains:
##   - "hub": InteractiveObject (the object's hub)
##   - "source": Node / ObjectBehavior (the triggering component)
##   - "player": Node (the player, if involved in the interaction)
##   - "event_name": StringName (name of the occurred event)
##   - "data": Dictionary (optional event payload data)

func execute(_ctx: Dictionary) -> void:
	pass
