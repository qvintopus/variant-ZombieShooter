## A floor area that shows a hint line (GameHudOverlay) while the player stands in
## it, and a few seconds after leaving. "{action}" in the text becomes its key
## (TutorialKeys). Placed as the map creator's "tutorial_hint" entity; radius is in
## floor cells around it.
class_name TutorialHintZone
extends Area2D

@export_multiline var text:String
## Half size of the zone in floor cells (a diamond of 2*radius+1 cells across).
@export var radius:int = 2
## Seconds the hint stays up after the player walks out.
@export var linger:float = 3.0
## Shown once per visit to the room only.
@export var once:bool = false

const CELL:Vector2 = Vector2(16, 8)

var _shown:bool

func _ready()->void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var _shape:CollisionPolygon2D = CollisionPolygon2D.new()
	var _r:float = float(radius) + 0.5
	_shape.polygon = PackedVector2Array([Vector2(0, -CELL.y * 2.0 * _r), Vector2(CELL.x * 2.0 * _r, 0),
		Vector2(0, CELL.y * 2.0 * _r), Vector2(-CELL.x * 2.0 * _r, 0)])
	add_child(_shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)

func _on_body_entered(_body:Node2D)->void:
	if once && _shown:
		return
	var _overlay:GameHudOverlay = GameHudOverlay.find(get_tree())
	if _overlay == null:
		return
	_shown = true
	_overlay.show_hint(TutorialKeys.format(text))

func _on_body_exited(_body:Node2D)->void:
	var _overlay:GameHudOverlay = GameHudOverlay.find(get_tree())
	if _overlay != null && _overlay.hint_text() == TutorialKeys.format(text):
		_overlay.show_hint(_overlay.hint_text(), linger)
