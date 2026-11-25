## Drives the first-time tutorial rooms (campaign "tutorial", baked in by
## GameLayoutBaker). Hints go to the room's GameHudOverlay line; "{action}" in a
## text becomes its key (TutorialKeys). Floor-bound hints (dash gap, boulders) are
## TutorialHintZone entities of the layout instead.
##
## T00 Training Grounds: walk every direction -> Section 1 (one crawler) starts, its
##   gate drops on the kill -> dash over the holes -> Section 2 locks the arena for
##   two waves -> stairs to T01.
## T01 Proving Pit: the boss section; winning opens the extract portal, which goes
##   straight to the Home Base (not the victory screen) and completes the tutorial.
## Death (GameOverDetect asks death_scene()): T00 starts over, T01 counts as done
##   and goes home.
class_name TutorialDirector
extends Node

const GROUP:StringName = &"tutorial_director"
const HOME_SCENE:String = "res://game/scenes/room_H00.tscn"
const START_SCENE:String = "res://game/scenes/room_T00.tscn"
const MOVE_ACTIONS:Array[StringName] = [&"up", &"left", &"down", &"right"]
## Seconds a passing hint (not a step instruction) stays up.
const SHORT:float = 4.0

enum Step {MOVE, CRAWLER, DASH, ARENA, STAIRS, BOSS_APPROACH, BOSS, EXTRACT, DONE}

## Layout key of the room (T00 / T01).
@export var room_key:String
@export var campaign_resource:CampaignResource
@export var room_state_resource:RoomStateResource
## The room's EnemyManager (its Section1 / Section2 children).
@export var enemy_manager:Node

var step:Step = Step.DONE
var _moved:Dictionary = {}
var _finishing:bool

func _ready()->void:
	add_to_group(GROUP)
	# after the aggregator's deferred restore (cleared sections of a revisit)
	_begin.call_deferred()

func section(index:int)->ArenaSection:
	return enemy_manager.get_node_or_null("Section%d" % index) as ArenaSection if enemy_manager != null else null

func is_boss_room()->bool:
	return room_key == "T01"

func _begin()->void:
	if is_boss_room():
		_begin_boss_room()
		return
	var _s1:ArenaSection = section(1)
	var _s2:ArenaSection = section(2)
	if _s1 != null:
		_s1.cleared.connect(_on_crawler_cleared)
	if _s2 != null:
		_s2.fight_started.connect(_on_arena_started)
		_s2.cleared.connect(_on_arena_cleared)
	if _s2 != null && _s2.is_cleared:
		_set_step(Step.DONE)
	elif _s1 != null && _s1.is_cleared:
		_set_step(Step.DASH)
	else:
		_set_step(Step.MOVE)

func _begin_boss_room()->void:
	var _boss:ArenaSection = section(1)
	_hook_extract()
	if _boss == null || _boss.is_cleared:
		_set_step(Step.EXTRACT)
		return
	_boss.fight_started.connect(_set_step.bind(Step.BOSS))
	_boss.cleared.connect(_set_step.bind(Step.EXTRACT))
	_set_step(Step.BOSS_APPROACH)

func _set_step(value:Step)->void:
	step = value
	set_process(step == Step.MOVE)
	match step:
		Step.MOVE:
			_hint(_move_text())
		Step.CRAWLER:
			_hint("A crawler! Punch it with {action_1}")
		Step.DASH:
			_hint("The gate is open - head on", SHORT)
		Step.ARENA:
			_hint("Locked in! Survive two waves", SHORT)
		Step.STAIRS:
			_hint("Cleared! Take the stairs down")
		Step.BOSS_APPROACH:
			_hint("Something big waits ahead. Boulders crack under bombs {ability_1}", SHORT + 2.0)
		Step.BOSS:
			_hide()
		Step.EXTRACT:
			_hint("Victory! Step into the EXTRACT portal to go home")
		Step.DONE:
			pass

func _process(_delta:float)->void:
	if step != Step.MOVE:
		return
	var _changed:bool = false
	for _action:StringName in MOVE_ACTIONS:
		if !_moved.has(_action) && InputMap.has_action(_action) && Input.is_action_pressed(_action):
			_moved[_action] = true
			_changed = true
	if !_changed:
		return
	if _moved.size() < MOVE_ACTIONS.size():
		_hint(_move_text())
		return
	moved_everywhere()

## Every direction walked: the crawler comes (tests call it directly).
func moved_everywhere()->void:
	for _action:StringName in MOVE_ACTIONS:
		_moved[_action] = true
	_set_step(Step.CRAWLER)
	var _s1:ArenaSection = section(1)
	if _s1 != null:
		_s1.try_start(null)

func _move_text()->String:
	var _keys:PackedStringArray = []
	for _action:StringName in MOVE_ACTIONS:
		if !_moved.has(_action):
			_keys.append("{%s}" % _action)
	return "Walk in every direction: %s" % " ".join(_keys)

func _on_crawler_cleared()->void:
	if step == Step.CRAWLER || step == Step.MOVE:
		_set_step(Step.DASH)

func _on_arena_started()->void:
	_set_step(Step.ARENA)

func _on_arena_cleared()->void:
	_set_step(Step.STAIRS)

## The victory exit leads home here (not to the victory screen) and ends the tutorial.
func _hook_extract()->void:
	for _portal:Portal in extract_portals():
		_portal.scene_path = HOME_SCENE
		_portal.body_entered.connect(_on_extract_entered)

func extract_portals()->Array[Portal]:
	var _list:Array[Portal] = []
	var _root:Node = owner if owner != null else get_parent()
	for _node:Node in _root.find_children("*", "Portal", true, false):
		if (_node as Portal).is_extract():
			_list.append(_node)
	return _list

func _on_extract_entered(_body:Node2D)->void:
	var _portal_open:bool = false
	for _portal:Portal in extract_portals():
		_portal_open = _portal_open || _portal.is_open
	if _portal_open:
		finish_tutorial()

## Won (extract): the tutorial is done, the run's loot goes home and the Home Base
## takes over.
func finish_tutorial()->void:
	if _finishing:
		return
	_finishing = true
	campaign_resource.complete_tutorial()
	RunSession.end_run()
	VictoryScreen.stash_run_loot()

## Where a death in this room leads (GameOverDetect).
func death_scene()->String:
	if is_boss_room():
		# a lost boss fight still completes the tutorial; the loot is lost as usual
		campaign_resource.complete_tutorial()
		return HOME_SCENE
	return START_SCENE

func _hint(text:String, duration:float = 0.0)->void:
	var _overlay:GameHudOverlay = GameHudOverlay.find(get_tree())
	if _overlay != null:
		_overlay.show_hint(TutorialKeys.format(text), duration)

func _hide()->void:
	var _overlay:GameHudOverlay = GameHudOverlay.find(get_tree())
	if _overlay != null:
		_overlay.hide_hint()
