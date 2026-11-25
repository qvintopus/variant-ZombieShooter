## Meta progress across games: New Game+ unlocks once a boss is killed and the
## player walks out through that boss room's victory exit. Also remembers which
## campaign the current run belongs to, so Try Again / Play Again restart it.
class_name CampaignResource
extends SaveableResource

signal updated

const NEW_GAME:String = "res://game/scenes/room_N00.tscn"
const NEW_GAME_PLUS:String = "res://game/scenes/room_P00.tscn"

## Saved: the title shows New Game+.
@export var ng_plus_unlocked:bool = false

## Saved: the first-time tutorial (T00 -> T01) has been played through. Until
## then the title only offers the tutorial; afterwards the Home Base.
@export var tutorial_complete:bool = false

## Saved: the Home Base first-visit explainer has been shown.
@export var home_intro_seen:bool = false

## Start room of the current run (not saved; set by FreshStart).
var start_scene:String = NEW_GAME

func unlock_ng_plus()->void:
	if ng_plus_unlocked:
		return
	ng_plus_unlocked = true
	save_resource()
	updated.emit()

func complete_tutorial()->void:
	if tutorial_complete:
		return
	tutorial_complete = true
	save_resource()
	updated.emit()

func mark_home_intro_seen()->void:
	if home_intro_seen:
		return
	home_intro_seen = true
	save_resource()
	updated.emit()

func restart_scene()->String:
	return start_scene if !start_scene.is_empty() else NEW_GAME

func reset_resource()->void:
	ng_plus_unlocked = false
	tutorial_complete = false
	home_intro_seen = false
	updated.emit()

func prepare_save()->Resource:
	var _data:CampaignResource = CampaignResource.new()
	_data.ng_plus_unlocked = ng_plus_unlocked
	_data.tutorial_complete = tutorial_complete
	_data.home_intro_seen = home_intro_seen
	return _data

func prepare_load(data:Resource)->void:
	ng_plus_unlocked = data.ng_plus_unlocked
	tutorial_complete = data.tutorial_complete if "tutorial_complete" in data else false
	home_intro_seen = data.home_intro_seen if "home_intro_seen" in data else false
	updated.emit()
