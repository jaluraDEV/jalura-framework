@tool
class_name QuestData
extends Resource

## Fully data-driven quest definition.
## Can be stored as a .tres file in res://resources/quests/ (including subfolders)
## and is automatically registered by QuestManager.

enum QuestState {
	NOT_STARTED = 0,
	ACTIVE = 1,
	COMPLETED = 2,
	READY_TO_TURN_IN = 3
}

enum QuestCategory {
	MAIN = 0,       ## Main story
	SIDE = 1,       ## Side quest
	DISCOVERY = 2   ## Island secret / exploration
}

@export_group("Basic Info")
@export var id: String = ""              ## Unique ID. If empty, the filename is used!
@export var title: String = ""
@export_multiline var description: String = ""
@export var category: QuestCategory = QuestCategory.SIDE

@export_group("Flow & Phases")
@export var sequential_objectives: bool = false ## If true, objectives are unlocked sequentially (step by step)
@export var auto_start: bool = false            ## Starts automatically as soon as all prerequisites are met

@export_group("Objectives")
@export var objectives: Array[QuestObjective] = []

@export_group("Rewards")
@export var coin_reward: int = 0         ## Coins / tickets
@export var energy_reward: int = 50      ## Energy / batteries
@export var reward_item_id: String = ""  ## Primary reward item
@export var reward_item_count: int = 1   ## Amount of the primary item
@export var reward_items: Dictionary = {} ## Optional additional items: {"item_id": amount}

@export_group("Staging")
@export var completion_dance_duration: float = 4.5

# Backward compatibility for legacy single-fetch quests
@export_group("Legacy Compatibility")
@export var target_item_id: String = ""
@export var target_item_count: int = 1

@export_group("NPC & Turn-In")
## Who gives the quest (must match npc_id on the QuestGiver)
@export var giver_npc_id: String = ""
## Who accepts turn-in. Empty = same NPC as giver
@export var turn_in_npc_id: String = ""
## Order when an NPC has multiple quests (lower = first)
@export var priority: int = 0
## Automatically remove items from inventory on turn-in
@export var consume_items_on_turn_in: bool = true

@export_group("Prerequisites")
## ALL must be met for the quest to be offered/started
@export var prerequisites: Array[QuestCondition] = []

@export_group("Dialogues")
@export var offer_dialogue: Array[String] = []     # Quest is offered
@export var reminder_dialogue: Array[String] = []  # Quest active, not yet finished
@export var turn_in_dialogue: Array[String] = []   # Turn-in
@export var after_dialogue: Array[String] = []     # Afterward, when talking to the NPC again

func are_all_objectives_completed() -> bool:
	if objectives.is_empty():
		return true
	for obj in objectives:
		if not obj.optional and not obj.is_completed():
			return false
	return true

func get_active_objectives() -> Array[QuestObjective]:
	if not sequential_objectives:
		return objectives.duplicate()
	var active: Array[QuestObjective] = []
	for obj in objectives:
		if not obj.is_completed():
			active.append(obj)
			break # Only the current objective is active
	return active

func get_current_objective() -> QuestObjective:
	var active := get_active_objectives()
	return active[0] if not active.is_empty() else null

func reset_objectives() -> void:
	for obj in objectives:
		obj.reset()

func get_objective_for_item(p_item_id: String) -> ItemObjective:
	for obj in get_active_objectives():
		if obj is ItemObjective and obj.item_id == p_item_id:
			return obj
	return null

func get_objective_for_location(p_location_id: String) -> LocationObjective:
	for obj in get_active_objectives():
		if obj is LocationObjective and obj.location_id == p_location_id:
			return obj
	return null

func get_objective_for_interact(p_interactable_id: String) -> InteractObjective:
	for obj in get_active_objectives():
		if obj is InteractObjective and obj.interactable_id == p_interactable_id:
			return obj
	return null

func get_objective_for_talk(p_npc_id: String) -> TalkObjective:
	for obj in get_active_objectives():
		if obj is TalkObjective and obj.npc_id == p_npc_id:
			return obj
	return null

func get_objective_for_event(p_event_name: String) -> CustomEventObjective:
	for obj in get_active_objectives():
		if obj is CustomEventObjective and obj.event_name == p_event_name:
			return obj
	return null
