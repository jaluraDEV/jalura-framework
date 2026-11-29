@tool
class_name ItemObjective
extends QuestObjective

## Objective: Collect or own a specific amount of an item.

@export var item_id: String = ""
@export var consume_on_turn_in: bool = true ## Whether this item is removed on turn-in
