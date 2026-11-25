## A boulder pile that blocks a passage until bombs (Q ability) blow it apart.
## Only ability damage counts: its hurtbox sits on the Destructible physics layer
## (5), which only the bomb's DamageCast scans, so fists, guns and enemies pass it by.
## Frames show the damage: 0 whole, 1 cracked, 2 crumbling, 3 rubble (collider off,
## AStar cell freed). A charging boss (BossCharge) smashes it in one go. The broken
## state is remembered per room (RoomStateResource.looted) for the rest of the run.
class_name BoulderGate
extends Node2D

signal hit(hits_left:int)
signal destroyed

## Bomb hits it takes before it crumbles.
@export var hits_to_break:int = 3
@export var sprite:Sprite2D
@export var body:StaticBody2D
@export var hurtbox:AreaReceiver2D
@export var astargrid_resource:AstarGridResource
@export var room_state_resource:RoomStateResource
@export var break_sound:SoundResource

const FRAME_WHOLE:int = 0
const FRAME_CRACKED:int = 1
const FRAME_CRUMBLING:int = 2
const FRAME_RUBBLE:int = 3
## Source tag of ability damage (Bomb).
const ABILITY_SOURCE:StringName = &"ability"

var hits_left:int
var is_broken:bool

func _ready()->void:
	hits_left = hits_to_break
	hurtbox.add_receiver(&"damage", _on_damage)
	if room_state_resource != null && room_state_resource.is_looted(_state_key()):
		_break(true)
		return
	sprite.frame = FRAME_WHOLE
	# AStar is filled once the room's grid is built (deferred, as BlockWall does).
	_set_solid.call_deferred(true)

func _state_key()->String:
	var _room:String = owner.scene_file_path if owner != null else ""
	return "%s:%s" % [_room, name]

func _on_damage(transmission:TransmissionResource)->void:
	var _data:DamageDataResource = transmission as DamageDataResource
	if is_broken || _data == null || _data.source_tag != ABILITY_SOURCE:
		transmission.failed()
		return
	transmission.success()
	take_hit()

## One bomb blast.
func take_hit()->void:
	if is_broken:
		return
	hits_left -= 1
	hit.emit(hits_left)
	if hits_left > 0:
		sprite.frame = damage_frame()
		_wobble()
		return
	_break(false)

## Frame of the damage taken so far (whole -> cracked -> crumbling).
func damage_frame()->int:
	if hits_left >= hits_to_break:
		return FRAME_WHOLE
	var _taken:float = 1.0 - float(hits_left) / float(hits_to_break)
	return FRAME_CRACKED if _taken < 0.5 else FRAME_CRUMBLING

## A charging boss runs straight through.
func smash()->void:
	if is_broken:
		return
	_break(false)

func _break(instant:bool)->void:
	is_broken = true
	hits_left = 0
	sprite.frame = FRAME_RUBBLE
	for _shape:Node in body.get_children():
		if _shape is CollisionPolygon2D || _shape is CollisionShape2D:
			_shape.set_deferred("disabled", true)
	hurtbox.set_deferred("monitorable", false)
	_set_solid.call_deferred(false)
	if room_state_resource != null:
		room_state_resource.mark_looted(_state_key())
	if instant:
		return
	if break_sound != null:
		break_sound.play_managed()
	destroyed.emit()

func _wobble()->void:
	var _tween:Tween = create_tween()
	for _x:float in [2.0, -2.0, 1.0, 0.0]:
		_tween.tween_property(sprite, "offset:x", _x, 0.04)

func _set_solid(solid:bool)->void:
	if astargrid_resource == null || astargrid_resource.value == null || astargrid_resource.tilemap_layer == null:
		return
	var _cell:Vector2i = astargrid_resource.tilemap_layer.local_to_map(global_position)
	if astargrid_resource.value.is_in_boundsv(_cell):
		astargrid_resource.value.set_point_solid(_cell, solid)
