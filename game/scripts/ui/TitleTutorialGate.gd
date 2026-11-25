## Title menu split by the tutorial flag: a first-time player only gets Start
## (the tutorial, room_T00); once it is complete the Home Base is the game's
## entry point and Start is gone. New Game / NG+ / Co-op live in the Home Base.
class_name TitleTutorialGate
extends Node

const TUTORIAL_SCENE:String = "res://game/scenes/room_T00.tscn"

@export var campaign_resource:CampaignResource
## Start button entry (PanelContainer) and its label.
@export var start_entry:Control
@export var start_label:Label
## Home Base button entry and its Button (focused once the tutorial is done).
@export var home_entry:Control
@export var home_button:Button
## Entries only shown after the tutorial (e.g. Upgrades).
@export var after_tutorial:Array[Control]
@export var menu_traverse_manager:Node

func _ready()->void:
	assert(campaign_resource != null)
	campaign_resource.load_resource()
	campaign_resource.updated.connect(_refresh)
	_refresh()

func _refresh()->void:
	var _done:bool = campaign_resource.tutorial_complete
	start_entry.visible = !_done
	if start_label != null:
		start_label.text = "Start"
	home_entry.visible = _done
	# MenuTraverseManager focuses the "." entry deferred (and again on Back),
	# so pointing it at Home Base is enough once Start is hidden.
	if _done && menu_traverse_manager != null && "focused_node" in menu_traverse_manager:
		menu_traverse_manager.focused_node["."] = menu_traverse_manager.get_path_to(home_button)
	if !_done:
		# MetaUpgradesEntry may show these on its own _ready; hide after it.
		_hide_after_tutorial.call_deferred()

func _hide_after_tutorial()->void:
	if campaign_resource.tutorial_complete:
		return
	for _entry:Control in after_tutorial:
		if is_instance_valid(_entry):
			_entry.visible = false
