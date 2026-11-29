@tool
class_name QuestCondition
extends Resource
## Base class for prerequisites. New conditions = new script overriding is_met().

func is_met(_quest_manager: Node) -> bool:
	return true
