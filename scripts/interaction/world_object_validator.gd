@tool
class_name WorldObjectValidator
extends RefCounted

## Validation tool for the modular world object system and the world map in Barnaby.
## Checks scenes, instances, and the path network for common level design mistakes:
## - Duplicate object_ids
## - Invalid or empty target_objects paths
## - Unknown item_ids in chests, pickups, trees, and exits
## - Unknown quest_ids and flags in triggers and conditions
## - Missing or inactive collisions
## - World map validation: registry integrity, spawns, reachability, doc sync

static func validate_scene(scene_root: Node) -> Dictionary:
	var result := {
		"valid": true,
		"object_count": 0,
		"errors": [] as Array[String],
		"warnings": [] as Array[String],
		"info": [] as Array[String]
	}

	if not scene_root:
		result["valid"] = false
		result["errors"].append("Scene root node is null!")
		return result

	var objects := _find_all_interactive_objects(scene_root)
	result["object_count"] = objects.size()

	# 1. Uniqueness of object_ids
	var ids_seen := {}
	for obj in objects:
		var oid := obj.object_id
		var obj_path: String = str(obj.get_path()) if obj.is_inside_tree() else String(obj.name)
		if oid.is_empty():
			result["warnings"].append("Object '%s' has an empty object_id! (Will be auto-generated at runtime)" % obj_path)
		elif ids_seen.has(oid):
			result["errors"].append("Duplicate object_id '%s' found on '%s' and '%s'!" % [oid, obj_path, ids_seen[oid]])
			result["valid"] = false
		else:
			ids_seen[oid] = obj_path

	# 2. Resolve autoloads for reference checks
	var tree := scene_root.get_tree() if scene_root.is_inside_tree() else (Engine.get_main_loop() as SceneTree)
	var inv: Node = tree.root.get_node_or_null("InventoryManager") if tree and tree.root else null
	var qm: Node = tree.root.get_node_or_null("QuestManager") if tree and tree.root else null
	var gf: Node = tree.root.get_node_or_null("GameFlags") if tree and tree.root else null

	# 3. Behavior and trigger checks per object
	for obj in objects:
		_validate_object(obj, inv, qm, gf, result)

	# 4. Water zone checks (Phase 3)
	_validate_water_zones(scene_root, result)

	if not result["errors"].is_empty():
		result["valid"] = false

	return result

static func _find_all_interactive_objects(node: Node) -> Array[InteractiveObject]:
	var list: Array[InteractiveObject] = []
	if node is InteractiveObject:
		list.append(node)
	for child in node.get_children():
		list.append_array(_find_all_interactive_objects(child))
	return list

static func _find_all_nodes_of_type(node: Node, target_type) -> Array[Node]:
	var list: Array[Node] = []
	if is_instance_of(node, target_type):
		list.append(node)
	for child in node.get_children():
		list.append_array(_find_all_nodes_of_type(child, target_type))
	return list

static func _validate_object(obj: InteractiveObject, inv: Node, qm: Node, gf: Node, result: Dictionary) -> void:
	var obj_path: String = str(obj.get_path()) if obj.is_inside_tree() else String(obj.name)

	# Behaviors present?
	var behaviors := obj.get_behaviors()
	if behaviors.is_empty():
		result["warnings"].append("Object '%s' has no ObjectBehavior children." % obj_path)

	# If ObjExit is used without a child behavior
	if obj is ObjExit:
		var oe := obj as ObjExit
		var has_tb := false
		for b in behaviors:
			if b is TransitionBehavior:
				has_tb = true
				break
		if not has_tb:
			if oe.target_scene_id.is_empty():
				result["errors"].append("Exit '%s': target_scene_id is empty!" % obj_path)
				result["valid"] = false
			if oe.is_locked and oe.key_item_id.is_empty() and oe.lock_conditions.is_empty() and not oe.key_item:
				result["warnings"].append("Exit '%s' is locked, but has neither key_item nor lock_conditions!" % obj_path)

	# Collision present?
	if obj.collision_mode != 0: # Not MANUAL
		var col_shape := obj.find_child("CollisionShape3D", true, false)
		if not col_shape and not obj.find_child("BodyCollider", true, false):
			result["info"].append("Object '%s' uses automatic collision generation (%d)." % [obj_path, obj.collision_mode])

	# Check individual behaviors
	for b in behaviors:
		# A. ContainerBehavior (Chests)
		if b is ContainerBehavior:
			var cb := b as ContainerBehavior
			if cb.is_locked and cb.key_item_id.is_empty() and cb.lock_conditions.is_empty():
				result["warnings"].append("Chest '%s' is locked, but has neither key_item_id nor lock_conditions!" % obj_path)
			if not cb.key_item_id.is_empty() and inv and inv.has_method("get_item_data"):
				if not inv.get_item_data(cb.key_item_id):
					result["warnings"].append("Chest '%s': key_item_id '%s' is unknown in InventoryManager!" % [obj_path, cb.key_item_id])
			for item in cb.contents:
				var item_id: String = str(item.get("item_id", item.get("id", "")))
				if not item_id.is_empty() and inv and inv.has_method("get_item_data"):
					if not inv.get_item_data(item_id):
						result["warnings"].append("Chest '%s': contents contain unknown item '%s'!" % [obj_path, item_id])

		# B. PickableBehavior (Pickups)
		elif b is PickableBehavior:
			var pb := b as PickableBehavior
			if not pb.item_id.is_empty() and inv and inv.has_method("get_item_data"):
				if not inv.get_item_data(pb.item_id):
					result["warnings"].append("Pickup '%s': item_id '%s' is unknown in InventoryManager!" % [obj_path, pb.item_id])

		# C. ShakeableBehavior (Trees)
		elif b is ShakeableBehavior:
			var sb := b as ShakeableBehavior
			if not sb.drop_item_id.is_empty() and inv and inv.has_method("get_item_data"):
				if not inv.get_item_data(sb.drop_item_id):
					result["warnings"].append("Shakeable '%s': drop_item_id '%s' is unknown in InventoryManager!" % [obj_path, sb.drop_item_id])

		# D. DoorBehavior (Doors)
		elif b is DoorBehavior:
			var db := b as DoorBehavior
			if db.is_locked and db.key_item_id.is_empty() and db.lock_conditions.is_empty():
				result["warnings"].append("Door '%s' is locked, but has neither key_item_id nor lock_conditions!" % obj_path)
			_validate_conditions(db.lock_conditions, obj_path, "Door", qm, gf, inv, result)
			_validate_conditions(db.auto_open_conditions, obj_path, "Door (auto_open)", qm, gf, inv, result)

		# E. SwitchBehavior (Levers / Switches)
		elif b is SwitchBehavior:
			var sw := b as SwitchBehavior
			for target_path in sw.target_objects:
				var target_node: Node = obj.get_node_or_null(target_path)
				if not target_node:
					target_node = sw.get_node_or_null(target_path)
				if not target_node and obj.get_tree() and obj.get_tree().current_scene:
					target_node = obj.get_tree().current_scene.get_node_or_null(target_path)
				if not target_node and obj.get_tree():
					target_node = obj.get_tree().root.get_node_or_null(target_path)

				if not target_node:
					result["errors"].append("Switch '%s': target_objects path '%s' does not exist!" % [obj_path, str(target_path)])
					result["valid"] = false
				elif not target_node.has_method(sw.target_method) and not (target_node is InteractiveObject and target_node.has_method(sw.target_method)):
					result["warnings"].append("Switch '%s': target '%s' does not have method '%s'!" % [obj_path, str(target_path), sw.target_method])

		# F. PressurePlateBehavior (Pressure plates)
		elif b is PressurePlateBehavior:
			var ppb := b as PressurePlateBehavior
			for target_path in ppb.target_objects:
				var target_node: Node = obj.get_node_or_null(target_path)
				if not target_node:
					target_node = ppb.get_node_or_null(target_path)
				if not target_node and obj.get_tree() and obj.get_tree().current_scene:
					target_node = obj.get_tree().current_scene.get_node_or_null(target_path)
				if not target_node and obj.get_tree():
					target_node = obj.get_tree().root.get_node_or_null(target_path)

				if not target_node:
					result["errors"].append("PressurePlate '%s': target_objects path '%s' does not exist!" % [obj_path, str(target_path)])
					result["valid"] = false

		# G. NPCBehavior (NPCs)
		elif b is NPCBehavior:
			var npcb := b as NPCBehavior
			if not npcb.npc_id.is_empty() and qm and qm.has_method("has_quest_for_npc"):
				pass

		# H. BouncePadBehavior (Bounce pads & trampolines)
		elif b is BouncePadBehavior:
			var bpb := b as BouncePadBehavior
			if bpb.bounce_velocity <= 0.0:
				result["warnings"].append("BouncePad '%s': bounce_velocity should be > 0 (default: 16.0)!" % obj_path)
			for target_path in bpb.target_objects:
				var target_node: Node = obj.get_node_or_null(target_path)
				if not target_node:
					target_node = bpb.get_node_or_null(target_path)
				if not target_node and obj.get_tree() and obj.get_tree().current_scene:
					target_node = obj.get_tree().current_scene.get_node_or_null(target_path)
				if not target_node and obj.get_tree():
					target_node = obj.get_tree().root.get_node_or_null(target_path)

				if not target_node:
					result["errors"].append("BouncePad '%s': target_objects path '%s' does not exist!" % [obj_path, str(target_path)])
					result["valid"] = false
				elif not target_node.has_method(bpb.target_method) and not (target_node is InteractiveObject and target_node.has_method(bpb.target_method)):
					result["warnings"].append("BouncePad '%s': target '%s' does not have method '%s'!" % [obj_path, str(target_path), bpb.target_method])

		# I. TransitionBehavior (Exits / Scene transitions)
		elif b is TransitionBehavior:
			var tb := b as TransitionBehavior
			if tb.target_scene_id.is_empty():
				result["errors"].append("Exit '%s': target_scene_id is empty!" % obj_path)
				result["valid"] = false
			else:
				var wm: WorldMap = null
				if ResourceLoader.exists("res://resources/world/world_map.tres"):
					wm = load("res://resources/world/world_map.tres") as WorldMap
				if wm and not wm.has_scene(tb.target_scene_id):
					result["errors"].append("Exit '%s': target scene '%s' is not registered in WorldMap!" % [obj_path, str(tb.target_scene_id)])
					result["valid"] = false

			if tb.target_spawn_id.is_empty():
				result["warnings"].append("Exit '%s': target_spawn_id is empty! (Uses fallback spawn)" % obj_path)

			if tb.is_locked and tb.key_item_id.is_empty() and tb.lock_conditions.is_empty() and not tb.key_item:
				result["warnings"].append("Exit '%s' is locked, but has neither key_item nor lock_conditions!" % obj_path)

			if not tb.key_item_id.is_empty() and inv and inv.has_method("get_item_data"):
				if not inv.get_item_data(tb.key_item_id):
					result["warnings"].append("Exit '%s': key_item_id '%s' is unknown in InventoryManager!" % [obj_path, tb.key_item_id])

			_validate_conditions(tb.lock_conditions, obj_path, "Exit", qm, gf, inv, result)

	# 4. Check triggers & actions
	for trig in obj.triggers:
		if not trig:
			continue
		if trig.actions.is_empty():
			result["warnings"].append("Object '%s': trigger for event '%s' has no actions!" % [obj_path, trig.event])
		for act in trig.actions:
			if act is ActivateTargetAction:
				var ata := act as ActivateTargetAction
				if not ata.target_path.is_empty():
					var target_node: Node = obj.get_node_or_null(ata.target_path)
					if not target_node and obj.get_tree() and obj.get_tree().current_scene:
						target_node = obj.get_tree().current_scene.get_node_or_null(ata.target_path)
					if not target_node and obj.get_tree():
						target_node = obj.get_tree().root.get_node_or_null(ata.target_path)
					if not target_node:
						result["errors"].append("Object '%s': ActivateTargetAction target path '%s' does not exist!" % [obj_path, str(ata.target_path)])
						result["valid"] = false
			elif act is StartQuestAction or act is CompleteQuestAction:
				var q_id: String = act.get("quest_id")
				if not q_id.is_empty() and qm and qm.has_method("has_quest"):
					if not qm.has_quest(q_id):
						result["warnings"].append("Object '%s': quest action references unknown quest '%s'!" % [obj_path, q_id])
			elif act is SetFlagAction:
				var sfa := act as SetFlagAction
				if sfa.flag_id.is_empty():
					result["warnings"].append("Object '%s': SetFlagAction has an empty flag_id!" % obj_path)

static func _validate_conditions(conditions: Array[QuestCondition], obj_path: String, prefix: String, qm: Node, gf: Node, inv: Node, result: Dictionary) -> void:
	for cond in conditions:
		if not cond:
			continue
		if cond is ItemCondition:
			var ic := cond as ItemCondition
			if not ic.item_id.is_empty() and inv and inv.has_method("get_item_data"):
				if not inv.get_item_data(ic.item_id):
					result["warnings"].append("%s '%s': ItemCondition references unknown item '%s'!" % [prefix, obj_path, ic.item_id])
		elif cond is FlagCondition:
			var fc := cond as FlagCondition
			if fc.flag_id.is_empty():
				result["warnings"].append("%s '%s': FlagCondition has an empty flag_id!" % [prefix, obj_path])
			elif gf and gf.has_method("has_flag"):
				if not gf.has_flag(fc.flag_id):
					result["info"].append("%s '%s': FlagCondition checks flag '%s'." % [prefix, obj_path, fc.flag_id])
		elif cond is CompositeCondition:
			var cc := cond as CompositeCondition
			_validate_conditions(cc.conditions, obj_path, "%s (Composite)" % prefix, qm, gf, inv, result)
		else:
			var q_id: String = str(cond.get("quest_id"))
			if not q_id.is_empty() and qm and qm.has_method("has_quest"):
				if not qm.has_quest(q_id):
					result["warnings"].append("%s '%s': QuestCondition references unknown quest '%s'!" % [prefix, obj_path, q_id])

## Validates the entire world map, all registered scenes, spawns, connections, and graph reachability.
static func validate_world_map(world_map: WorldMap = null) -> Dictionary:
	var result := {
		"valid": true,
		"scene_count": 0,
		"connection_count": 0,
		"errors": [] as Array[String],
		"warnings": [] as Array[String],
		"info": [] as Array[String]
	}

	if not world_map:
		if ResourceLoader.exists("res://resources/world/world_map.tres"):
			world_map = load("res://resources/world/world_map.tres") as WorldMap
		else:
			result["valid"] = false
			result["errors"].append("No WorldMap provided and 'res://resources/world/world_map.tres' does not exist!")
			return result

	if not world_map:
		result["valid"] = false
		result["errors"].append("WorldMap could not be loaded!")
		return result

	var entries := world_map.scenes
	result["scene_count"] = entries.size()

	# 1. Start-scene check
	if world_map.start_scene_id.is_empty():
		result["warnings"].append("WorldMap: start_scene_id is not set!")
	elif not world_map.has_scene(world_map.start_scene_id):
		result["errors"].append("WorldMap: start_scene_id '%s' is not registered in scenes!" % str(world_map.start_scene_id))
		result["valid"] = false

	# 2. Uniqueness of scene_ids & file existence
	var seen_ids := {}
	for entry in entries:
		if not entry:
			result["warnings"].append("WorldMap: An entry is null!")
			continue
		var sid := str(entry.scene_id)
		if sid.is_empty():
			result["errors"].append("WorldMap: Entry with empty scene_id found!")
			result["valid"] = false
			continue
		if seen_ids.has(sid):
			result["errors"].append("WorldMap: Duplicate scene_id '%s' found!" % sid)
			result["valid"] = false
		else:
			seen_ids[sid] = entry.scene_path

		if entry.scene_path.is_empty():
			result["errors"].append("WorldMap: Scene '%s' has no scene_path!" % sid)
			result["valid"] = false
		elif not ResourceLoader.exists(entry.scene_path) and not FileAccess.file_exists(entry.scene_path):
			result["errors"].append("WorldMap: Scene '%s' file does not exist: '%s'!" % [sid, entry.scene_path])
			result["valid"] = false

	# 3. Instantiate scenes, collect spawns & exits
	var scene_spawns := {}
	var scene_exits := {}
	var instanced_scenes := {}

	for entry in entries:
		if not entry or entry.scene_id.is_empty() or entry.scene_path.is_empty():
			continue
		var sid: StringName = entry.scene_id
		scene_spawns[sid] = [] as Array[StringName]
		scene_exits[sid] = [] as Array[Dictionary]

		if not ResourceLoader.exists(entry.scene_path) and not FileAccess.file_exists(entry.scene_path):
			continue

		var packed := load(entry.scene_path) as PackedScene
		if not packed:
			result["errors"].append("WorldMap: Scene '%s' could not be loaded as PackedScene: '%s'!" % [str(sid), entry.scene_path])
			result["valid"] = false
			continue

		var inst = packed.instantiate()
		if not inst:
			result["errors"].append("WorldMap: Scene '%s' could not be instantiated!" % str(sid))
			result["valid"] = false
			continue

		instanced_scenes[sid] = inst

		# Collect spawns
		var spawn_nodes := _find_all_nodes_of_type(inst, SpawnPoint)
		for sp in spawn_nodes:
			var sp_point := sp as SpawnPoint
			if not sp_point.spawn_id.is_empty():
				scene_spawns[sid].append(sp_point.spawn_id)

		# If no SpawnPoint nodes with spawn_id exist, look for default SpawnPoint
		if scene_spawns[sid].is_empty():
			var default_sp = inst.find_child("SpawnPoint", true, false)
			if default_sp:
				scene_spawns[sid].append(&"SpawnPoint")
			else:
				result["warnings"].append("Scene '%s' (%s) has no recognizable SpawnPoints!" % [str(sid), entry.scene_path])

		# Collect exits: A) TransitionBehavior on InteractiveObjects
		var interactive_objs := _find_all_interactive_objects(inst)
		for iobj in interactive_objs:
			for b in iobj.get_behaviors():
				if b is TransitionBehavior:
					var tb := b as TransitionBehavior
					scene_exits[sid].append({
						"target_scene_id": tb.target_scene_id,
						"target_spawn_id": tb.target_spawn_id,
						"obj_name": iobj.name,
						"is_locked": tb.is_locked,
						"lock_conditions": tb.lock_conditions
					})
					result["connection_count"] += 1

		# Collect exits: B) Legacy DoorTrigger3D or nodes with target_scene_path
		var all_children := inst.find_children("*", "Area3D", true, false)
		for child in all_children:
			var target_path = child.get("target_scene_path")
			if target_path != null and not str(target_path).is_empty():
				var target_sid := world_map.find_scene_id_by_path(str(target_path))
				var raw_sp = child.get("target_spawn_id")
				var target_sp := StringName("")
				if raw_sp != null and not str(raw_sp).is_empty() and str(raw_sp) != "<null>":
					target_sp = StringName(str(raw_sp))
				scene_exits[sid].append({
					"target_scene_id": target_sid,
					"target_spawn_id": target_sp,
					"obj_name": child.name,
					"is_locked": false,
					"lock_conditions": []
				})
				result["connection_count"] += 1

	# 4. Validate exits (target scene & target spawn)
	for from_sid in scene_exits:
		for exit_info in scene_exits[from_sid]:
			var to_sid: StringName = exit_info["target_scene_id"]
			var to_spawn: StringName = exit_info["target_spawn_id"]

			if to_sid.is_empty():
				result["errors"].append("Scene '%s' object '%s': target scene is empty!" % [str(from_sid), exit_info["obj_name"]])
				result["valid"] = false
				continue

			if not world_map.has_scene(to_sid):
				result["errors"].append("Scene '%s' object '%s': target scene '%s' is not registered in WorldMap!" % [str(from_sid), exit_info["obj_name"], str(to_sid)])
				result["valid"] = false
			else:
				# Check target spawn
				if not to_spawn.is_empty() and str(to_spawn) != "<null>" and scene_spawns.has(to_sid):
					var spawns: Array = scene_spawns[to_sid]
					if not spawns.has(to_spawn):
						result["warnings"].append("Scene '%s' object '%s': target spawn '%s' does not exist in target scene '%s'!" % [str(from_sid), exit_info["obj_name"], str(to_spawn), str(to_sid)])

	# 5. Counterpart check (notice for one-way connections)
	for from_sid in scene_exits:
		for exit_info in scene_exits[from_sid]:
			var to_sid: StringName = exit_info["target_scene_id"]
			if not scene_exits.has(to_sid):
				continue
			var has_return := false
			for return_exit in scene_exits[to_sid]:
				if return_exit["target_scene_id"] == from_sid:
					has_return = true
					break
			if not has_return:
				result["info"].append("One-way connection: '%s' -> '%s' has no direct counterpart in '%s' (allowed)." % [str(from_sid), str(to_sid), str(to_sid)])

	# 6. Graph reachability check from start_scene_id
	var start_sid := world_map.start_scene_id
	if world_map.has_scene(start_sid):
		var reachable := {}
		var queue: Array[StringName] = [start_sid]
		reachable[start_sid] = true

		while not queue.is_empty():
			var curr: StringName = queue.pop_front()
			if scene_exits.has(curr):
				for exit_info in scene_exits[curr]:
					var nxt: StringName = exit_info["target_scene_id"]
					if world_map.has_scene(nxt) and not reachable.has(nxt):
						reachable[nxt] = true
						queue.append(nxt)

		for entry in world_map.get_game_entries():
			var sid: StringName = entry.scene_id
			if not reachable.has(sid):
				result["warnings"].append("Scene '%s' is unreachable from start_scene_id '%s' via the path network!" % [str(sid), str(start_sid)])

	# 7. Doc consistency check (docs/world_map.md)
	if FileAccess.file_exists("res://docs/world_map.md"):
		var doc_file := FileAccess.open("res://docs/world_map.md", FileAccess.READ)
		if doc_file:
			var doc_text := doc_file.get_as_text()
			for entry in world_map.get_game_entries():
				if not doc_text.contains(str(entry.scene_id)):
					result["warnings"].append("Doc mismatch: Scene '%s' is not mentioned in 'docs/world_map.md'!" % str(entry.scene_id))

	# Cleanup memory of instantiated scenes
	for sid in instanced_scenes:
		var n: Node = instanced_scenes[sid]
		if is_instance_valid(n):
			n.free()

	if not result["errors"].is_empty():
		result["valid"] = false

	return result

## Performs a full validation across the world map and all contained scenes.
static func validate_all(world_map: WorldMap = null) -> Dictionary:
	var map_result := validate_world_map(world_map)
	if not world_map and ResourceLoader.exists("res://resources/world/world_map.tres"):
		world_map = load("res://resources/world/world_map.tres") as WorldMap

	if world_map:
		for entry in world_map.get_game_entries():
			if not entry.scene_path.is_empty() and ResourceLoader.exists(entry.scene_path):
				var packed := load(entry.scene_path) as PackedScene
				if packed:
					var inst := packed.instantiate()
					if inst:
						var scene_res := validate_scene(inst)
						for err in scene_res["errors"]:
							map_result["errors"].append("[%s] %s" % [entry.scene_id, err])
						for wrn in scene_res["warnings"]:
							map_result["warnings"].append("[%s] %s" % [entry.scene_id, wrn])
						for inf in scene_res["info"]:
							map_result["info"].append("[%s] %s" % [entry.scene_id, inf])
						if not scene_res["valid"]:
							map_result["valid"] = false
						inst.free()

	return map_result

const WaterZoneClass = preload("res://scripts/interaction/water_zone.gd")

static func _validate_water_zones(scene_root: Node, result: Dictionary) -> void:
	var water_zones := _find_all_water_zones(scene_root)
	var names_seen := {}

	for zone in water_zones:
		var zname: String = zone.zone_name.strip_edges()
		var zpath: String = str(zone.get_path()) if zone.is_inside_tree() else String(zone.name)

		# 1. Check name & prevent duplicates
		if zname.is_empty():
			result["warnings"].append("WaterZone '%s' has an empty zone_name!" % zpath)
		elif names_seen.has(zname):
			result["errors"].append("Duplicate WaterZone name '%s' on '%s' and '%s'!" % [zname, zpath, names_seen[zname]])
			result["valid"] = false
		else:
			names_seen[zname] = zpath

		# 2. Check size (must be positive and > 0)
		if zone.size.x <= 0.0 or zone.size.y <= 0.0:
			result["errors"].append("WaterZone '%s' has no valid size: %s (size must be > 0)!" % [zpath, zone.size])
			result["valid"] = false

		# 3. Respawn check
		if zone.respawn_mode == WaterZoneClass.RespawnMode.FIXED_SPAWN_POINT:
			var target_pos: Vector3 = zone.get_respawn_position()
			if not is_instance_valid(zone.fixed_respawn_point) and zone.fixed_respawn_position == Vector3.ZERO:
				result["errors"].append("WaterZone '%s' uses FIXED_SPAWN_POINT, but has neither fixed_respawn_point nor fixed_respawn_position assigned!" % zpath)
				result["valid"] = false
			elif target_pos.y <= zone.get_surface_y():
				result["warnings"].append("WaterZone '%s': Fixed respawn point is at or below the water surface (Y=%.2f <= Surface=%.2f)!" % [zpath, target_pos.y, zone.get_surface_y()])

static func _find_all_water_zones(node: Node) -> Array:
	var list: Array = []
	if is_instance_of(node, WaterZoneClass):
		list.append(node)
	for child in node.get_children():
		list.append_array(_find_all_water_zones(child))
	return list
