## Key names for tutorial hints: "{up}" / "{action_2}" ... in a hint text become
## the bound key ("W", "Space", "LMB") so rebinding keeps the hints right.
class_name TutorialKeys
extends RefCounted

const MOUSE_NAMES:Dictionary = {MOUSE_BUTTON_LEFT: "LMB", MOUSE_BUTTON_RIGHT: "RMB", MOUSE_BUTTON_MIDDLE: "MMB"}

## Name of the first keyboard / mouse event bound to `action` (else its first event).
static func key_name(action:StringName)->String:
	if !InputMap.has_action(action):
		return String(action)
	var _events:Array[InputEvent] = InputMap.action_get_events(action)
	for _event:InputEvent in _events:
		if _event is InputEventKey:
			var _key:InputEventKey = _event
			var _code:Key = _key.keycode
			if _code == KEY_NONE:
				_code = DisplayServer.keyboard_get_keycode_from_physical(_key.physical_keycode)
			return OS.get_keycode_string(_code)
		if _event is InputEventMouseButton:
			return MOUSE_NAMES.get((_event as InputEventMouseButton).button_index, "Mouse")
	for _event:InputEvent in _events:
		if _event is InputEventJoypadButton:
			var _index:int = (_event as InputEventJoypadButton).button_index
			return ["A", "B", "X", "Y"][_index] if _index < 4 else "Btn %d" % _index
	return String(action)

## Replaces every "{action}" with "[key]".
static func format(text:String)->String:
	var _out:String = text
	var _at:int = _out.find("{")
	while _at != -1:
		var _end:int = _out.find("}", _at)
		if _end == -1:
			break
		var _action:String = _out.substr(_at + 1, _end - _at - 1)
		var _name:String = "[%s]" % key_name(StringName(_action))
		_out = _out.substr(0, _at) + _name + _out.substr(_end + 1)
		_at = _out.find("{", _at + _name.length())
	return _out
