class_name CompositeCondition
extends QuestCondition

## Combines multiple conditions logically (AND = all, OR = at least one).

enum Mode {
	AND = 0, ## All sub-conditions must be met
	OR = 1   ## At least one sub-condition must be met
}

@export var mode: Mode = Mode.AND
@export var conditions: Array[QuestCondition] = []

func is_met(quest_manager: Node) -> bool:
	if conditions.is_empty():
		return true
		
	if mode == Mode.AND:
		for cond in conditions:
			if cond and not cond.is_met(quest_manager):
				return false
		return true
	else: # Mode.OR
		for cond in conditions:
			if cond and cond.is_met(quest_manager):
				return true
		return false
