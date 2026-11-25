## Game-owned HUD overlay drawn on top of the template's game_hud.
## The "Room cleared" / "Cleared" banner now lives in the template GameHud's
## WaveLabel (see wave_label.gd), so this overlay's label is kept hidden.
## It also carries the tutorial / first-visit hint line (show_hint), built in code
## under the wave banner.
class_name GameHudOverlay
extends CanvasLayer

const GROUP: StringName = &"game_hud_overlay"
const HINT_FONT_SIZE: int = 10
const HINT_TOP: float = 40.0
const HINT_FADE: float = 0.25

## Legacy cleared banner, now superseded by the WaveLabel. Kept hidden.
@export var cleared_label: Label

## Shared flag (BoolResource): true when the current room is cleared.
@export var room_cleared_resource: BoolResource

var hint_label: Label
var _hint_tween: Tween
## Bumped on each show/hide so an older timed hide doesn't clear a newer hint.
var _hint_serial: int = 0

func _ready() -> void:
	add_to_group(GROUP)
	if cleared_label != null:
		cleared_label.visible = false
	_build_hint()

## The current room's overlay, or null.
static func find(tree: SceneTree) -> GameHudOverlay:
	return tree.get_first_node_in_group(GROUP) as GameHudOverlay if tree != null else null

func _build_hint() -> void:
	hint_label = Label.new()
	hint_label.name = "HintLabel"
	hint_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hint_label.offset_top = HINT_TOP
	hint_label.offset_left = 24.0
	hint_label.offset_right = -24.0
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.add_theme_font_size_override("font_size", HINT_FONT_SIZE)
	hint_label.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	hint_label.add_theme_color_override("font_outline_color", Color.BLACK)
	hint_label.add_theme_constant_override("outline_size", 3)
	hint_label.visible = false
	add_child(hint_label)

## Shows `text` until hide_hint (duration <= 0) or for `duration` seconds.
func show_hint(text: String, duration: float = 0.0) -> void:
	_hint_serial += 1
	var _serial: int = _hint_serial
	hint_label.text = text
	hint_label.visible = true
	_fade_to(1.0)
	if duration > 0.0:
		get_tree().create_timer(duration, false).timeout.connect(func () -> void:
			if _serial == _hint_serial:
				hide_hint())

func hide_hint() -> void:
	_hint_serial += 1
	if hint_label == null || !hint_label.visible:
		return
	_fade_to(0.0, func () -> void: hint_label.visible = false)

func hint_text() -> String:
	return hint_label.text if hint_label != null && hint_label.visible else ""

func _fade_to(alpha: float, done: Callable = Callable()) -> void:
	if _hint_tween != null:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_property(hint_label, "modulate:a", alpha, HINT_FADE)
	if done.is_valid():
		_hint_tween.tween_callback(done)
