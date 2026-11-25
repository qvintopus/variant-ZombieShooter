## First-time tutorial: the title shows only Start until tutorial_complete, then Home
## Base; room_T00 walks the steps (move -> crawler gate -> two dash pits -> a gun -> locked arena of
## two waves -> stairs); room_T01 has the boss band trigger, the weakened boss, the
## boulder alcove (only bombs break boulders) and an extract that goes home; deaths
## restart T00 / finish the tutorial from T01.
## Saving is locked (SaveableResource.persist_locked), so no real save is touched.
##   Godot --headless --path . res://game/tests/tutorial_check.tscn
extends Node

const TD:String = "res://addons/top_down/"
const T00:String = "res://game/scenes/room_T00.tscn"
const T01:String = "res://game/scenes/room_T01.tscn"
const H00:String = "res://game/scenes/room_H00.tscn"
const CAMPAIGN:String = "res://game/resources/campaign_resource.tres"

var failures:int = 0
var checks:int = 0
var campaign:CampaignResource
var state:RoomStateResource

func check(condition:bool, label:String)->void:
	checks += 1
	if !condition:
		failures += 1
		printerr("FAIL: ", label)

func _ready()->void:
	SaveableResource.persist_locked = true
	# the game registers its input actions at boot; tests press them
	(load(TD + "resources/global_resources/action_resource.tres") as ActionResource)._initialize()
	campaign = load(CAMPAIGN)
	state = load(TD + "resources/global_resources/room_state_resource.tres")
	await _check_title()
	await _check_t00()
	await _check_t01()
	await _check_home()
	_release_input()
	print("tutorial_check: %d checks, %d failures" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)

# --- title ---------------------------------------------------------------------

func _check_title()->void:
	campaign.tutorial_complete = false
	var _title:Node = (load("res://game/scenes/title.tscn") as PackedScene).instantiate()
	add_child(_title)
	await _frames(3)
	var _menu:String = "MarginContainer/Control/Body/TitleMenu/"
	check(_title.get_node_or_null(_menu + "Coop") == null, "title has no Co-op button")
	check(_title.get_node_or_null(_menu + "NewGamePlus") == null, "title has no New Game+ button")
	var _start:Control = _title.get_node(_menu + "NewGame")
	var _home:Control = _title.get_node(_menu + "HomeBase")
	var _upgrades:Control = _title.get_node(_menu + "Upgrades")
	check(_start.visible && !_home.visible && !_upgrades.visible, "first time: only Start (no Home Base / Upgrades)")
	check((_title.get_node(_menu + "NewGame/Label") as Label).text == "Start", "Start label")
	check(String(_title.get_node("NewGameComponent").scene_path) == T00, "Start leads to the tutorial")
	campaign.complete_tutorial()
	await _frames(2)
	check(!_start.visible && _home.visible, "after the tutorial: Home Base instead of Start")
	var _traverse:Node = _title.get_node("MenuTraverseManager")
	check(_traverse.focused_node["."] == _traverse.get_path_to(_home.get_node("Button")), "Home Base gets the menu focus")
	_title.queue_free()
	await _frames(2)
	campaign.tutorial_complete = false

# --- T00 -----------------------------------------------------------------------

func _check_t00()->void:
	state.reset_resource()
	var _room:Node = (load(T00) as PackedScene).instantiate()
	add_child(_room)
	await _frames(10)
	var _director:TutorialDirector = _room.get_node_or_null("TutorialDirector")
	check(_director != null, "T00 has a TutorialDirector")
	if _director == null:
		_free(_room)
		return
	var _s1:ArenaSection = _room.get_node("EnemyManager/Section1")
	var _s2:ArenaSection = _room.get_node("EnemyManager/Section2")
	var _player:Node2D = _player_node()
	var _floor:TileMapLayer = _room.get_node("Background/FloorLayer")
	check(_director.step == TutorialDirector.Step.MOVE, "T00 starts on the walk step")
	check(_hint().contains("Walk"), "walk hint shown (%s)" % _hint())
	check(!_s1.fight_active, "crawler waits for the walk")
	check(_s2.waves.size() == 2 && _s2.waves[0].count == 8 && _s2.waves[1].count == 8, "arena: two waves of 8")
	var _walls:Dictionary = _walls_by_section(_room)
	check(!_walls.get([_s1, ArenaDoorBlock.WallMode.GATE], []).is_empty(), "a section 1 gate exists")
	check(_walls.get([_s1, ArenaDoorBlock.WallMode.BARRIER], []).is_empty(), "no section 1 barrier (return stays open)")
	check(_all_raised(_walls.get([_s1, ArenaDoorBlock.WallMode.GATE], []), true), "crawler gate is up")

	# walk every way
	for _action:StringName in TutorialDirector.MOVE_ACTIONS:
		Input.action_press(_action)
		await _frames(3)
		Input.action_release(_action)
		await _frames(1)
	await _frames(3)
	check(_director.step == TutorialDirector.Step.CRAWLER, "walking every way brings the crawler")
	check(_s1.fight_active, "crawler section started")
	check(_hint().contains("crawler"), "punch hint shown (%s)" % _hint())
	_s1.set_process(false)
	_s1.mark_cleared()
	await _frames(25)
	check(_all_raised(_walls[[_s1, ArenaDoorBlock.WallMode.GATE]], false), "the kill drops the gate")
	check(_director.step == TutorialDirector.Step.DASH, "dash step after the crawler")

	# the dash gap: walking in falls, a dash crosses
	var _health:HealthResource = _player.get_node("ResourceNode").get_resource("health")
	var _start_hp:float = _health.hp
	_player.global_position = _floor.map_to_local(Vector2i(19, 17))
	await _frames(5)
	check(_hint().contains("dash") || _hint().contains("Dash"), "hint zone at the gap (%s)" % _hint())
	# two pits, each crossed with its own dash
	await _dash_from(_player, _floor, Vector2i(20, 17))
	var _cell:Vector2i = _floor.local_to_map(_player.global_position)
	check(_cell.x >= 22 && _cell.x < 24, "a dash crosses the first pit (landed at %s)" % _cell)
	check(_health.hp == _start_hp, "no fall in the first pit (hp %s -> %s)" % [_start_hp, _health.hp])
	_player.global_position = _floor.map_to_local(Vector2i(23, 17))
	await _frames(5)
	check(_hint().contains("second pit"), "second pit hint (%s)" % _hint())
	await _dash_from(_player, _floor, Vector2i(23, 17))
	_cell = _floor.local_to_map(_player.global_position)
	check(_cell.x >= 25, "a second dash crosses the second pit (landed at %s)" % _cell)
	check(_health.hp == _start_hp, "no fall in the second pit (hp %s -> %s)" % [_start_hp, _health.hp])
	_player.global_position = _floor.map_to_local(Vector2i(20, 17))
	await _frames(5)
	_hold([&"right", &"down"])
	await _seconds(1.2)
	_release_input()
	await _seconds(1.5)
	check(_health.hp < _start_hp, "walking into the gap falls (hp %s -> %s)" % [_start_hp, _health.hp])
	_health.hp = _health.max_hp

	# the gun before the arena: the stairs wait for it
	var _stairs:SceneEntry = _room.get_node("Behind/Stairs")
	check(!_stairs.visible && _stairs.collision_mask == 0, "stairs shut until the gun is picked up")
	var _inventory:ItemCollectionResource = load(TD + "resources/ItemCollectionResource/weapon_inventory.tres")
	check(_inventory.list.is_empty(), "no gun before the pickup")
	# the gun lies down a side path, past boulders that only bombs break
	var _boulders:Array[Node] = _room.find_children("*", "BoulderGate", true, false)
	check(_boulders.size() == 3, "3 boulders seal the gun path (%d)" % _boulders.size())
	_player.global_position = _floor.map_to_local(Vector2i(28, 21))
	await _frames(5)
	check(_hint().contains("boulders"), "boulder hint on the side path (%s)" % _hint())
	if !_boulders.is_empty():
		var _middle:BoulderGate = _boulders[1]
		var _frames_seen:Array[int] = []
		for i:int in _middle.hits_to_break:
			await _bomb_at(_room, _middle.global_position + Vector2(0, 10))
			_frames_seen.append(_middle.sprite.frame)
		check(_frames_seen == [BoulderGate.FRAME_CRACKED, BoulderGate.FRAME_CRUMBLING, BoulderGate.FRAME_RUBBLE],
			"each blast shows more damage (frames %s)" % [_frames_seen])
		check(_boulders.all(func (b:Node)->bool: return (b as BoulderGate).is_broken), "three blasts clear the whole line")
	var _spot:Node2D = _room.get_node("StartingWeapon/WeaponSpot1")
	_player.global_position = _spot.global_position + Vector2(16, 0)
	await _frames(5)
	check(_hint().contains("gun"), "gun hint (%s)" % _hint())
	_player.global_position = _spot.global_position
	await _frames(15)
	check(_inventory.list.size() == 1 && GameLayoutBaker.TUTORIAL_WEAPONS.has(_inventory.list[0].resource_name),
		"picked up a gun (%s)" % [_inventory.list.map(func (i:ItemResource)->String: return i.resource_name)])
	check(_stairs.visible && _stairs.collision_mask != 0, "the pickup opens the stairs")

	# the arena
	_player.global_position = _floor.map_to_local(Vector2i(43, 12))
	await _frames(10)
	check(_s2.fight_active, "the arena trigger starts section 2")
	check(_director.step == TutorialDirector.Step.ARENA, "arena step")
	check(_all_raised(_walls[[_s2, ArenaDoorBlock.WallMode.BARRIER]], true), "arena barrier locks the way back")
	check(_all_raised(_walls[[_s2, ArenaDoorBlock.WallMode.GATE]], true), "arena exit gate is up")
	_s2.set_process(false)
	_s2.mark_cleared()
	await _frames(25)
	check(_all_raised(_walls[[_s2, ArenaDoorBlock.WallMode.BARRIER]], false), "barrier drops after the waves")
	check(_all_raised(_walls[[_s2, ArenaDoorBlock.WallMode.GATE]], false), "exit gate drops after the waves")
	check(_director.step == TutorialDirector.Step.STAIRS, "stairs step")
	check(_stairs.scene_path == T01, "T00 stairs lead to T01")

	check(_director.death_scene() == T00, "a T00 death restarts T00")
	check(!campaign.tutorial_complete, "a T00 death doesn't complete the tutorial")
	_free(_room)
	await _frames(3)

# --- T01 -----------------------------------------------------------------------

func _check_t01()->void:
	state.reset_resource()
	var _room:Node = (load(T01) as PackedScene).instantiate()
	add_child(_room)
	await _frames(10)
	var _director:TutorialDirector = _room.get_node_or_null("TutorialDirector")
	check(_director != null && _director.is_boss_room(), "T01 has a boss-room TutorialDirector")
	if _director == null:
		_free(_room)
		return
	var _boss:ArenaSection = _room.get_node("EnemyManager/Section1")
	check(_boss.waves.size() == 1 && _boss.waves[0].is_boss, "T01: one boss wave")
	var _instance:InstanceResource = _boss.waves[0].instance_list[0]
	check(_instance.scene_path.ends_with("giant_zombie_tutorial_boss.tscn"), "the tutorial giant zombie")
	var _band:int = _room.get_node("ArenaEntry").get_children().filter(func (n:Node)->bool: return n is CollisionPolygon2D).size()
	check(_band == 12, "trigger band: two cells deep across the corridor (%d cells)" % _band)
	check(!_boss.fight_active, "boss waits for the trigger")
	var _extracts:Array[Portal] = _director.extract_portals()
	check(_extracts.size() == 1 && _extracts[0].scene_path == H00, "extract leads home")

	# the weakened boss
	var _spawn_at:Vector2 = (_room.get_node("EnemySpawnPoints/SpawnBoss") as Node2D).global_position
	# (a lambda can't assign an outer local: take the returned node)
	var _boss_node:Node2D = _instance.instance(func (n:Node2D)->void:
		n.global_position = _spawn_at) as Node2D
	await _frames(3)
	if _boss_node != null:
		var _hp:HealthResource = _boss_node.get_node("ResourceNode").get_resource("health")
		check(_hp.max_hp > 0 && _hp.max_hp < 450, "tutorial boss is weaker (max hp %s)" % _hp.max_hp)
		_boss_node.get_node("PoolNode").pool_return() if _boss_node.has_node("PoolNode") else _boss_node.queue_free()
	else:
		check(false, "tutorial boss spawns")
	await _frames(3)

	# boulders: only bombs break them
	var _boulders:Array[Node] = _room.find_children("*", "BoulderGate", true, false)
	check(_boulders.size() == 3, "3 boulders seal the alcove (%d)" % _boulders.size())
	if !_boulders.is_empty():
		var _rock:BoulderGate = _boulders[0]
		var _punch:DamageDataResource = DamageDataResource.new()
		_punch.transmission_name = &"damage"
		_punch.source_tag = &""
		_punch.send_transmission(_rock.hurtbox)
		check(_rock.hits_left == _rock.hits_to_break, "a punch does nothing to a boulder")
		await _bomb_at(_room, _rock.global_position + Vector2(0, 10))
		check(_rock.hits_left == _rock.hits_to_break - 1 && _rock.sprite.frame == BoulderGate.FRAME_CRACKED, "a bomb cracks it")
		for i:int in _rock.hits_to_break - 1:
			await _bomb_at(_room, _rock.global_position + Vector2(0, 10))
		check(_rock.is_broken && _rock.sprite.frame == BoulderGate.FRAME_RUBBLE, "more bombs break it")
		await _frames(2)
		var _shape:CollisionPolygon2D = _rock.body.get_child(0)
		check(_shape.disabled, "broken boulder no longer blocks")
		check(state.is_looted(_rock._state_key()), "broken boulder is remembered")

	# a charging boss smashes a boulder in its way
	if _boulders.size() > 1:
		var _rock2:BoulderGate = _boulders[1]
		var _charger:Node2D = _instance.instance(func (n:Node2D)->void:
			n.global_position = _rock2.global_position + Vector2(0, 40)) as Node2D
		await _frames(3)
		var _found:Array[Node] = _charger.find_children("*", "BossCharge", true, false)
		check(!_found.is_empty(), "the tutorial boss can charge")
		if !_found.is_empty():
			var _charge:BossCharge = _found[0]
			_charge.global_direction = (_rock2.global_position - _charger.global_position).normalized()
			for i:int in 40:
				_charge._smash_boulder_ahead()
				if _rock2.is_broken:
					break
				_charger.global_position += _charge.global_direction
				await get_tree().physics_frame
			check(_rock2.is_broken, "a boss charge smashes a boulder")
		_charger.get_node("PoolNode").pool_return() if _charger.has_node("PoolNode") else _charger.queue_free()
		await _frames(3)

	# the alcove chest always holds a weapon
	var _boxes:Array[Node] = _room.find_children("*", "LootBox", true, false)
	check(_boxes.size() == 1 && (_boxes[0] as LootBox).guaranteed_weapon, "alcove chest set to always drop a weapon")
	if !_boxes.is_empty():
		var _drops:Array[String] = []
		var _box:LootBox = _boxes[0]
		_box.paid_out.connect(func (drop:String, _amount:int, _weapon:ItemResource)->void: _drops.append(drop))
		_box._use()
		await _frames(3)
		check(_drops == ["weapon"], "the chest drops a weapon (%s)" % [_drops])

	# the fight starts on the band, and a loss goes home finished
	var _player:Node2D = _player_node()
	var _floor:TileMapLayer = _room.get_node("Background/FloorLayer")
	_player.global_position = _floor.map_to_local(Vector2i(14, 20))
	await _frames(10)
	check(_boss.fight_active, "walking onto the band starts the boss fight")
	_boss.set_process(false)
	check(_director.death_scene() == H00, "a boss-room death goes home")
	check(campaign.tutorial_complete, "a boss-room death completes the tutorial")
	campaign.tutorial_complete = false
	_director.finish_tutorial()
	check(campaign.tutorial_complete, "extract completes the tutorial")
	campaign.tutorial_complete = false
	_free(_room)
	await _frames(3)

# --- H00 ------------------------------------------------------------------------

func _check_home()->void:
	campaign.home_intro_seen = false
	var _room:Node = (load(H00) as PackedScene).instantiate()
	add_child(_room)
	await _frames(10)
	var _tutorial_stairs:HomeExitGate = null
	for _node:Node in _room.find_children("HomeExit*", "HomeExitGate", true, false):
		if (_node as HomeExitGate).scene_path == T00:
			_tutorial_stairs = _node
	check(_tutorial_stairs != null, "the Home Base has stairs to the tutorial")
	if _tutorial_stairs != null:
		check(_tutorial_stairs.title_label.text == "TUTORIAL", "tutorial stairs are signed TUTORIAL")
	check(_hint().contains("Home Base"), "first visit explains the Home Base (%s)" % _hint())
	check(campaign.home_intro_seen, "the intro is marked seen")
	# a second visit (with saving locked, the stairs' load_resource() resets the
	# campaign flags, so drive the check through HomeBase directly)
	campaign.home_intro_seen = true
	var _overlay:GameHudOverlay = GameHudOverlay.find(get_tree())
	_overlay.hide_hint()
	await _seconds(0.4)
	(_room.get_node("HomeBase") as HomeBase)._ready_intro()
	await _frames(3)
	check(!_hint().contains("Home Base"), "the intro shows only once (%s)" % _hint())
	_room.queue_free()
	await _frames(3)

# --- helpers -------------------------------------------------------------------

## A player runs up to the pit edge and dashes (a dash covers ~25 px, the pit ~10 px).
func _dash_from(player:Node2D, floor_layer:TileMapLayer, cell:Vector2i)->void:
	player.global_position = floor_layer.map_to_local(cell) + Vector2(6, 3)
	await _frames(3)
	_hold([&"right", &"down"])
	await _frames(2)
	Input.action_press(&"action_2")
	await _frames(2)
	Input.action_release(&"action_2")
	await _seconds(0.9)
	_release_input()
	await _frames(5)

func _bomb_at(room:Node, pos:Vector2)->void:
	var _bomb:Node2D = (load(TD + "scenes/abilities/bomb.tscn") as PackedScene).instantiate()
	room.add_child(_bomb)
	_bomb.setup(pos, pos, false)
	await _frames(2)
	_bomb.global_position = pos
	_bomb.explode()
	await _frames(2)

func _walls_by_section(room:Node)->Dictionary:
	var _by:Dictionary = {}
	for _node:Node in room.find_children("*", "ArenaDoorBlock", true, false):
		var _block:ArenaDoorBlock = _node
		_by.get_or_add([_block.section, _block.mode], []).append(_block)
	return _by

func _all_raised(blocks:Array, raised:bool)->bool:
	if blocks.is_empty():
		return false
	for _block:ArenaDoorBlock in blocks:
		if _block.is_raised() != raised:
			return false
	return true

func _player_node()->Node2D:
	return (load(TD + "resources/ReferenceNodeResources/player_reference.tres") as ReferenceNodeResource).node

func _hint()->String:
	var _overlay:GameHudOverlay = GameHudOverlay.find(get_tree())
	return _overlay.hint_text() if _overlay != null else ""

func _hold(actions:Array)->void:
	for _action:StringName in actions:
		Input.action_press(_action)

func _release_input()->void:
	for _action:StringName in [&"up", &"down", &"left", &"right", &"action_2"]:
		if InputMap.has_action(_action):
			Input.action_release(_action)

func _free(room:Node)->void:
	for _section:Node in room.find_children("Section*", "ArenaSection", true, false):
		_section.set_process(false)
	room.queue_free()

func _frames(count:int)->void:
	for i:int in count:
		await get_tree().physics_frame

func _seconds(time:float)->void:
	await get_tree().create_timer(time).timeout
