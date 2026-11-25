## Writes the tutorial room layouts (game/rooms/layouts/room_T00.tres, room_T01.tres)
## from the maps below; bake them afterwards with build_rooms (-- T00 T01). The map
## creator edits the written layouts like any other room; rerunning this overwrites them.
##   Godot --headless --path . res://game/tools/make_tutorial_layouts.tscn
## It also puts the TUTORIAL and NEW GAME+ stairs into the Home Base layout (room_H00), once.
##
## Map chars (x = column, y = row; "+x" is screen bottom-right):
##   .  floor            o  hole (no floor)    #  forced wall (no floor)
##   P  player spawn     D  stairs (door)      R  portal back    V  victory exit
##   c  spawn, section 1 s  spawn, section 2   B  boss spawn
##   a  gate, section 1  b  gate, section 2    2  barrier, section 2   1 barrier, section 1
##   y  trigger, sect. 2 t  trigger, section 1 &  boulder gate     L  loot box
##   !  hint zone (texts in order of the hints list, row by row)
extends Node

const LAYOUTS_DIR:String = "res://game/rooms/layouts/"
## Sandstone floor (tileset source 40, plain atlas 0:3).
const FLOOR:Vector3i = Vector3i(40, 0, 3)

# T00 Training Grounds: two-lobed yard (walk, then the crawler) | gate | a corridor
# with two dash pits | a side path sealed by boulders down to the gun nook (the
# stairs stay shut until the gun is taken) | bend | oval arena with pillars | dog-leg
# to the stairs
const T00_MAP:Array[String] = [
	"                                                                            ",
	"                                                                            ",
	"                                                                            ",
	"                                                                            ",
	"                                                        .....               ",
	"                                                      .........             ",
	"                                                  .............             ",
	"                                                 s.........s....            ",
	"                                               ................             ",
	"   ...                                         ................             ",
	" .......                       .........2..y......##...........             ",
	" ..........                    .........2..y...................             ",
	".............                  .........2..y.....................b....      ",
	" .............                 .........2..y.................s...b....      ",
	" ..............                .........2..y..........s..........b....      ",
	" ................a...o..o...........         ....................b....      ",
	" ...........c....a...o..o...........         ....................b......    ",
	" .....P..........a.!.o.!o...........          .................    .....    ",
	" ................a...o..o...........          ...........##....    .....    ",
	" ................a...o..o...........           ...............     .....    ",
	"  .............            ...                 ..s............     ..D..    ",
	"   .R.........             .!.                   .........s.       .....    ",
	"   ..........              ...                    .........        .....    ",
	"   ........                &&&                        .                     ",
	"                           ...                                              ",
	"                           ...                                              ",
	"                          ......                                            ",
	"                         .....!.                                            ",
	"                         ...W...                                            ",
	"                         .......                                            ",
	"                          ......                                            ",
	"                           ...                                              ",
	"                                                                            ",
]

# T01 Proving Pit: entry nook | corridor (barrier, then the trigger band across it) |
# oval boss arena with a lobe and pillars; up a short path, boulders seal an alcove
# whose chest always holds a weapon
const T01_MAP:Array[String] = [
	"                         .                ",
	"                       .....              ",
	"                      ...L...             ",
	"                      .......             ",
	"                       .....              ",
	"                        ...               ",
	"                        &&&               ",
	"                        ...        .      ",
	"                        ...     .......   ",
	"                        ................  ",
	"                      ...!............... ",
	"                    ................R.... ",
	"                   .......................",
	"                  ....................... ",
	"                  ....................... ",
	"                 .....##...........V....  ",
	"                 ......................   ",
	"   ...           .....................    ",
	"  .......1....tt......................    ",
	" ........1....tt..........B............   ",
	" ..D.....1....tt......................    ",
	" ........1....tt......................    ",
	"  .......1....tt......................    ",
	"   ......1....tt...............#......    ",
	"                  .............#.....     ",
	"                  ...................     ",
	"                   .................      ",
	"                    ...............       ",
	"                      ...........         ",
	"                        .......           ",
	"                                          ",
	"                                          ",
]

func _ready()->void:
	var _ok:bool = true
	_ok = _save(_t00()) && _ok
	_ok = _save(_t01()) && _ok
	_ok = _add_home_stairs() && _ok
	get_tree().quit(0 if _ok else 1)

func _save(layout:RoomLayoutResource)->bool:
	var _path:String = LAYOUTS_DIR.path_join("room_%s.tres" % layout.key)
	var _err:Error = ResourceSaver.save(layout, _path)
	print("make_tutorial_layouts: %s -> %s (%s)" % [layout.key, _path, error_string(_err)])
	return _err == OK

## Builds a layout from map rows; `hints` are the "!" texts and `doors` the "D" props, in
## map order, `portals` the "R" props.
func _from_map(rows:Array[String], hints:Array[Dictionary], doors:Array[Dictionary], portals:Array[Dictionary])->RoomLayoutResource:
	var _layout:RoomLayoutResource = RoomLayoutResource.new()
	var _hint_index:int = 0
	var _door_index:int = 0
	var _portal_index:int = 0
	var _entities:Array[LayoutEntity] = []
	for _y:int in rows.size():
		var _row:String = rows[_y]
		for _x:int in _row.length():
			var _c:String = _row[_x]
			var _cell:Vector2i = Vector2i(_x, _y)
			match _c:
				" ":
					continue
				"o":
					# the wall pass would close the gap (empty cells next to floor)
					_layout.hole_overrides[_cell] = true
					_layout.wall_overrides[_cell] = false
					continue
				"#":
					# a pillar: no floor, a wall instead of the hole an enclosed gap becomes
					_layout.wall_overrides[_cell] = true
					_layout.hole_overrides[_cell] = false
					continue
			_layout.floor[_cell] = FLOOR
			match _c:
				"P": _entities.append(LayoutEntity.make(&"player_spawn", _cell))
				"c": _entities.append(LayoutEntity.make(&"spawn", _cell, {"section": 1}))
				"s": _entities.append(LayoutEntity.make(&"spawn", _cell, {"section": 2}))
				"B": _entities.append(LayoutEntity.make(&"boss_spawn", _cell))
				"a": _entities.append(LayoutEntity.make(&"gate", _cell, {"section": 1, "mode": 1}))
				"b": _entities.append(LayoutEntity.make(&"gate", _cell, {"section": 2, "mode": 1}))
				"1": _entities.append(LayoutEntity.make(&"barrier", _cell, {"section": 1}))
				"2": _entities.append(LayoutEntity.make(&"barrier", _cell, {"section": 2}))
				"t": _entities.append(LayoutEntity.make(&"trigger", _cell, {"section": 1}))
				"y": _entities.append(LayoutEntity.make(&"trigger", _cell, {"section": 2}))
				"&": _entities.append(LayoutEntity.make(&"boulder", _cell))
				"L": _entities.append(LayoutEntity.make(&"loot_box", _cell, {"weapon": true}))
				"W": _entities.append(LayoutEntity.make(&"weapon_spot", _cell))
				"V": _entities.append(LayoutEntity.make(&"victory", _cell))
				"!":
					_entities.append(LayoutEntity.make(&"tutorial_hint", _cell, hints[_hint_index]))
					_hint_index += 1
				"D":
					_entities.append(LayoutEntity.make(&"door", _cell, doors[_door_index]))
					_door_index += 1
				"R":
					_entities.append(LayoutEntity.make(&"portal", _cell, portals[_portal_index]))
					_portal_index += 1
	_layout.entities = _entities
	_open_hole_edges(_layout)
	return _layout

## A hole strip splits the floor: the wall pass puts the +x/+y edge walls of the floor
## before it on the last floor cells (colliders over the hole) and leaves the void
## past the strip's ends open. Clear those walls, close the ends.
func _open_hole_edges(layout:RoomLayoutResource)->void:
	for _cell:Vector2i in layout.hole_overrides.keys():
		for _back:Vector2i in [Vector2i(-1, 0), Vector2i(0, -1)]:
			var _floor:Vector2i = _cell + _back
			if !layout.floor.has(_floor):
				continue
			layout.wall_overrides[_floor] = false
			# that floor cell's other +x/+y edge wall went with it: put it outside
			for _out:Vector2i in [_floor + Vector2i(1, 0), _floor + Vector2i(0, 1)]:
				if !layout.floor.has(_out) && !layout.hole_overrides.has(_out):
					layout.wall_overrides[_out] = true
		for _side:Vector2i in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var _next:Vector2i = _cell + _side
			if !layout.floor.has(_next) && !layout.hole_overrides.has(_next):
				layout.wall_overrides[_next] = true

func _t00()->RoomLayoutResource:
	var _layout:RoomLayoutResource = _from_map(T00_MAP,
		# (map order: row by row)
		[{"text": "A pit! Walk up to the edge, then dash across with {action_2}", "radius": 1},
			{"text": "Once more - dash over the second pit with {action_2}", "radius": 1},
			{"text": "A gun lies past these boulders. Bomb them with {ability_1} - three blasts", "radius": 2},
			{"text": "Walk over the gun to take it, then shoot with {action_1}", "radius": 1}],
		[{"tag": "t00_t01", "connect_tag": "t01_t00", "room": "room_T01"}],
		[{"tag": "t00_t01p", "connect_tag": "t01_t00p", "room": "room_T01", "waits_for": "room_T01"}])
	_layout.key = "T00"
	_layout.display_name = "Training Grounds"
	_layout.campaign = &"tutorial"
	_layout.look = "sandstone"
	_layout.start = true
	_layout.sections = [
		{"waves": [{"count": 1, "enemies": ["zombie_crawler"]}]},
		{"waves": [
			{"count": 8, "enemies": ["zombie", "zombie_crawler"]},
			{"count": 8, "enemies": ["zombie", "zombie_crawler"]},
		], "spawn_density": 2},
	]
	return _layout

func _t01()->RoomLayoutResource:
	var _layout:RoomLayoutResource = _from_map(T01_MAP,
		[{"text": "Boulders seal a chest with a weapon. Bomb them with {ability_1}", "radius": 3}],
		[{"tag": "t01_t00", "connect_tag": "t00_t01", "room": "room_T00"}],
		[{"tag": "t01_t00p", "connect_tag": "t00_t01p", "room": "room_T00", "waits_for": "room_T01"}])
	_layout.key = "T01"
	_layout.display_name = "Proving Pit"
	_layout.campaign = &"tutorial"
	_layout.look = "sandstone"
	_layout.accent = "bloody"
	_layout.boss_section = 1
	_layout.sections = [
		{"waves": [{"count": 1, "display_name": "GIANT ZOMBIE", "enemies": ["tutorial_giant_zombie"], "is_boss": true}]},
	]
	return _layout

## Cell of the Home Base's stairs back to the tutorial (next to the mission stairs).
const HOME_TUTORIAL_STAIRS:Vector2i = Vector2i(50, 44)
## The New Game+ stairs (the title no longer offers New Game+).
const HOME_NG_PLUS_STAIRS:Vector2i = Vector2i(44, 44)

func _add_home_stairs()->bool:
	var _path:String = LAYOUTS_DIR.path_join("room_H00.tres")
	var _home:RoomLayoutResource = load(_path)
	var _scenes:Array = []
	for _entity:LayoutEntity in _home.entities_of(&"home_exit"):
		_scenes.append(_entity.props.get("scene", ""))
	var _added:bool = false
	if !_scenes.has(TutorialDirector.START_SCENE):
		_home.entities.append(LayoutEntity.make(&"home_exit", HOME_TUTORIAL_STAIRS,
			{"scene": TutorialDirector.START_SCENE, "title": "TUTORIAL"}))
		_added = true
	if !_scenes.has(CampaignResource.NEW_GAME_PLUS):
		_home.entities.append(LayoutEntity.make(&"home_exit", HOME_NG_PLUS_STAIRS,
			{"scene": CampaignResource.NEW_GAME_PLUS, "title": "NEW GAME+", "ng_plus": true}))
		_added = true
	if !_added:
		print("make_tutorial_layouts: H00 already has the tutorial and New Game+ stairs")
		return true
	return _save(_home)
