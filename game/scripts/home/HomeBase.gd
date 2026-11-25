## Home base room (room_H00, opened from the title): no fights, the piston memory
## grid, a water gun and the weapons the player keeps between missions.
##
## Like FreshStart it runs in _enter_tree, before PlayerSpawner._ready: a stale
## carried player and transition state are cleared and the run state is reset.
## Then the player is handed the stashed weapons, and _ready puts the dropped ones
## back where they were. The state is saved whenever it changes.
class_name HomeBase
extends Node

const WATER_GUN:String = "Water Gun"
## First visit (after the tutorial): a few hint lines explain the home base once.
const CAMPAIGN:CampaignResource = preload("res://game/resources/campaign_resource.tres")
const INTRO_LINES:PackedStringArray = [
	"Welcome to your Home Base - you return here after every mission",
	"Weapons you extract with are kept here. Use the chest and the workbenches",
	"Co-op: play with friends from the comms terminal",
	"Take the MISSION stairs to start a run, or TUTORIAL to practice again",
]
const INTRO_LINE_TIME:float = 4.5

@export var player_reference:ReferenceNodeResource
@export var scene_transition_resource:SceneTransitionResource
## Run-scoped state reset on arrival (score, loot, weapon upgrades, inventory, rooms)
@export var run_resources:Array[Resource]
@export var home_base_resource:HomeBaseResource
@export var weapon_inventory:ItemCollectionResource
@export var weapon_database:ItemCollectionResource
@export var item_pickup_instance_resource:InstanceResource
## Where the water gun lies while nobody has it
@export var water_gun_spot:Node2D
@export var piston_grid:PistonGrid
## Backpack weapons (inventory grid) are kept like the quick-slot ones
@export var inventory_grid:InventoryGridResource = preload("res://addons/top_down/resources/global_resources/inventory_grid.tres")
## The home chest (HomeChest): its cells are saved in home_base_resource.chest
@export var chest_grid:InventoryGridResource = preload("res://addons/top_down/resources/global_resources/home_chest_grid.tres")

## Set by depart(): the stash went out with the player, don't save it back
var _departed:bool
## A co-op guest standing in the host's home base: what lies around, the pistons
## and levers are the host's (NetEntities, NetHome). Our own stash stays as it is
## at home and nothing here is saved.
var guest_mode:bool
var _save_queued:bool

func _enter_tree()->void:
	guest_mode = Net.is_guest()
	# A saved run stays saved for Continue, it just isn't played from here.
	RunSession.suspend()
	var _carried:Node = player_reference.node
	if _carried != null:
		player_reference.remove_reference(_carried)
		if is_instance_valid(_carried) && _carried.get_parent() == null:
			_carried.queue_free()
	scene_transition_resource.next_scene_path = ""
	scene_transition_resource.entry_tag = ""
	scene_transition_resource.entry_match = null
	for _resource:Resource in run_resources:
		if _resource != null:
			_resource.reset_resource()
	if guest_mode:
		# empty-handed: take what the host left lying around
		weapon_inventory.set_selected(0)
		return
	home_base_resource.loadout = ""
	# coins, meat and slime held between runs (InventoryCarry)
	InventoryCarry.apply(home_base_resource, inventory_grid)
	for _name:String in home_base_resource.stash_inventory:
		var _item:ItemResource = HomeBaseResource.find_item(weapon_database, _name)
		if _item != null && weapon_inventory.list.size() < weapon_inventory.max_items:
			weapon_inventory.list.append(_item)
		elif _item != null && inventory_grid != null && inventory_grid.put_weapon(_item):
			pass
		elif _item != null:
			# more than the inventory holds: lies in the control room (no "pos")
			home_base_resource.dropped.append({"item": _name})
	weapon_inventory.set_selected(0)

func _ready()->void:
	tree_exiting.connect(_on_tree_exiting)
	if guest_mode:
		# the host's grid comes over the network; ours isn't loaded here
		if piston_grid != null:
			piston_grid.home_base_resource = null
		return
	if piston_grid != null:
		piston_grid.home_base_resource = home_base_resource
		piston_grid.changed.connect(queue_save)
		piston_grid.stepped.connect(queue_save)
	# a guest picking up one of our weapons takes it off the floor
	item_pickup_instance_resource.updated.connect(queue_save)
	weapon_inventory.updated.connect(queue_save)
	if inventory_grid != null:
		inventory_grid.changed_cells.connect(queue_save)
	if chest_grid != null:
		chest_grid.load_layout(home_base_resource.chest, weapon_database)
		chest_grid.changed_cells.connect(queue_save)
	# pickups need the room's parent references, set during the room's _ready
	_place_pickups.call_deferred()
	if Net.is_ghost():
		_place_rejoin_portal.call_deferred()
	_ready_intro()

## Starts the first-visit explainer unless it was seen already.
func _ready_intro()->void:
	# CONST.prop would read a stale compile-time value: go through a var
	var _campaign:CampaignResource = CAMPAIGN
	if !_campaign.home_intro_seen:
		_play_intro.call_deferred()

## The first-visit explainer on the HUD hint line; seen once it starts.
func _play_intro()->void:
	var _overlay:GameHudOverlay = GameHudOverlay.find(get_tree())
	if _overlay == null:
		return
	var _campaign:CampaignResource = CAMPAIGN
	_campaign.mark_home_intro_seen()
	for _line:String in INTRO_LINES:
		if !is_inside_tree():
			return
		_overlay.show_hint(_line)
		await get_tree().create_timer(INTRO_LINE_TIME, false).timeout
	if is_inside_tree():
		_overlay.hide_hint()

## Co-op ghost: a portal back into the host's game, near where we stand.
const PORTAL_OFFSETS:Array[Vector2] = [Vector2(48, -24), Vector2(-48, -24), Vector2(48, 24), Vector2(64, 0), Vector2(-64, 0)]

func _place_rejoin_portal()->void:
	var _room:Node = get_parent()
	var _spawner:Node2D = _room.get_node_or_null("PlayerSpawner") as Node2D
	var _origin:Vector2 = _spawner.global_position if _spawner != null else Vector2.ZERO
	var _at:Vector2 = _origin + PORTAL_OFFSETS[0]
	for _offset:Vector2 in PORTAL_OFFSETS:
		if _on_floor(_origin + _offset):
			_at = _origin + _offset
			break
	var _portal:RejoinPortal = RejoinPortal.new()
	var _parent:Node = _room.get_node_or_null("WallLayer_Ysorted")
	(_parent if _parent != null else _room).add_child(_portal)
	_portal.global_position = _at

func _place_pickups()->void:
	# save once a dropped pickup is really in the room (a drop's `updated` comes
	# before the pickup is added) and once one is taken
	var _parent:Node = item_pickup_instance_resource.parent_reference_resource.node
	if _parent != null && !_parent.child_entered_tree.is_connected(_on_room_child):
		_parent.child_entered_tree.connect(_on_room_child)
		_parent.child_exiting_tree.connect(_on_room_child)
	for _entry:Dictionary in home_base_resource.dropped_loot:
		var _id:String = _entry.get("id", "")
		var _pos:Vector2 = _entry.get("pos", Vector2.ZERO)
		if LootItems.can_spawn(_id) && _on_floor(_pos):
			LootItems.spawn(_id, 1, _pos)
	var _has_water_gun:bool = _holds(WATER_GUN)
	for _entry:Dictionary in home_base_resource.dropped:
		var _item:ItemResource = HomeBaseResource.find_item(weapon_database, _entry.get("item", ""))
		if _item == null:
			continue
		_has_water_gun = _has_water_gun || _item.resource_name == WATER_GUN
		var _spot:Vector2 = water_gun_spot.global_position if water_gun_spot != null else Vector2.ZERO
		var _pos:Vector2 = _entry.get("pos", _spot)
		# a save from an older layout can put it outside the room
		_spawn_pickup(_item, _pos if _on_floor(_pos) else _spot)
	if !_has_water_gun && water_gun_spot != null:
		_spawn_pickup(HomeBaseResource.find_item(weapon_database, WATER_GUN), water_gun_spot.global_position)

func _on_floor(pos:Vector2)->bool:
	if piston_grid == null || piston_grid.floor_layer == null:
		return true
	var _floor:TileMapLayer = piston_grid.floor_layer
	return _floor.get_cell_source_id(_floor.local_to_map(_floor.to_local(pos))) != -1

func _spawn_pickup(item:ItemResource, pos:Vector2)->void:
	if item == null:
		return
	item_pickup_instance_resource.instance(func (inst:ItemPickup)->void:
		inst.item_resource = item
		inst.global_position = pos
		inst.success.connect(queue_save)
	)

## Weapons handed over while we're here (a co-op ghost's share of a victory):
## they're put down by the water gun spot and saved with the room.
func receive_weapons(items:Array[ItemResource])->void:
	var _spot:Vector2 = water_gun_spot.global_position if water_gun_spot != null else Vector2.ZERO
	for _i:int in items.size():
		_spawn_pickup(items[_i], _spot + Vector2(10.0 * (_i + 1), 4.0 * (_i % 2)))
	queue_save()

func _holds(item_name:String)->bool:
	for _item:ItemResource in weapon_inventory.list:
		if _item != null && _item.resource_name == item_name:
			return true
	if chest_grid != null && !guest_mode && chest_grid.weapon_names().has(item_name):
		return true
	return inventory_grid != null && inventory_grid.weapon_names().has(item_name)

## Pickups lying in the room (freed ones were just picked up)
func pickups()->Array[ItemPickup]:
	var _list:Array[ItemPickup] = []
	var _parent:Node = item_pickup_instance_resource.parent_reference_resource.node
	if _parent == null:
		return _list
	for _child:Node in _parent.get_children():
		if _child is ItemPickup && !_child.is_queued_for_deletion() && _child.item_resource != null:
			_list.append(_child)
	return _list

func _on_room_child(node:Node)->void:
	if !is_inside_tree() || _departed:
		return
	if node is ItemPickup || loot_point(node) != null:
		queue_save()

## A loot pickup's CollectingPoint (coin, meat, slime, crystal) still lying out, or null
static func loot_point(node:Node)->CollectingPoint:
	for _child:Node in node.get_children():
		if _child is CollectingPoint && !_child.item_id.is_empty():
			var _pool:PoolNode = _child.pool_node
			return null if _pool != null && _pool.pool_was_requested else _child
	return null

## Loot pickups lying in the room
func loot_pickups()->Array[Dictionary]:
	var _list:Array[Dictionary] = []
	var _parent:Node = item_pickup_instance_resource.parent_reference_resource.node
	if _parent == null:
		return _list
	for _child:Node in _parent.get_children():
		if _child is Node2D && !_child.is_queued_for_deletion():
			var _point:CollectingPoint = loot_point(_child)
			if _point != null:
				_list.append({"id": String(_point.item_id), "pos": _child.global_position})
	return _list

## Weapons carried and lying around, by name
func owned_weapons()->PackedStringArray:
	var _names:PackedStringArray = []
	for _item:ItemResource in weapon_inventory.list:
		if _item != null:
			_names.append(_item.resource_name)
	if inventory_grid != null:
		_names.append_array(inventory_grid.weapon_names())
	if chest_grid != null && !guest_mode:
		_names.append_array(chest_grid.weapon_names())
	for _pickup:ItemPickup in pickups():
		_names.append(_pickup.item_resource.resource_name)
	return _names

## Deferred so a weapon just dropped is already lying in the room
func queue_save()->void:
	if _save_queued:
		return
	_save_queued = true
	_deferred_save.call_deferred()

## Gone from the tree by then (the room was left): the exit save already ran
func _deferred_save()->void:
	if !is_inside_tree():
		_save_queued = false
		return
	save_state()

func save_state()->void:
	_save_queued = false
	if _departed || guest_mode:
		return
	if piston_grid != null:
		piston_grid.save_to(home_base_resource)
	var _dropped:Array[Dictionary] = []
	for _pickup:ItemPickup in pickups():
		_dropped.append({"item": _pickup.item_resource.resource_name, "pos": _pickup.global_position})
	home_base_resource.dropped = _dropped
	home_base_resource.dropped_loot = loot_pickups()
	var _stash:PackedStringArray = []
	for _item:ItemResource in weapon_inventory.list:
		if _item != null:
			_stash.append(_item.resource_name)
	if inventory_grid != null:
		_stash.append_array(inventory_grid.weapon_names())
	home_base_resource.stash_inventory = _stash
	if chest_grid != null:
		home_base_resource.chest = chest_grid.save_layout()
	InventoryCarry.capture(home_base_resource, inventory_grid)
	home_base_resource.save_resource()

## Leaving for a mission with at most one gun: it becomes the run's loadout,
## FreshStart hands it over in the start room.
func depart()->void:
	if guest_mode:
		# into the host's mission with the first weapon in hand (no save: none of
		# this is ours); FreshStart hands it over
		var _first:ItemResource = weapon_inventory.list[clampi(weapon_inventory.selected, 0, weapon_inventory.list.size() - 1)] if !weapon_inventory.list.is_empty() else null
		home_base_resource.loadout = _first.resource_name if _first != null else ""
		_departed = true
		return
	save_state()
	if Net.is_host():
		# guests leave with one weapon each; the rest of ours they held stays here
		for _name:String in Net.players.guest_spare_weapons():
			home_base_resource.dropped.append({"item": _name})
	var _held:PackedStringArray = home_base_resource.stash_inventory
	home_base_resource.loadout = _held[0] if !_held.is_empty() else ""
	home_base_resource.stash_inventory = PackedStringArray()
	home_base_resource.save_resource()
	_departed = true

## Co-op guest leaving its own home base for the host's mission (NetPlayers
## follows the host there): like the stairs, only the gun in hand goes along.
## An electrician takes it out of the stash (a victory brings it home again); a
## ghost-tier guest keeps nothing from the host's run, so it goes with a borrowed
## copy and the stash stays as it is.
func lend_to_host()->void:
	if guest_mode || _departed:
		return
	save_state()
	var _first:ItemResource = weapon_inventory.list[clampi(weapon_inventory.selected, 0, weapon_inventory.list.size() - 1)] if !weapon_inventory.list.is_empty() else null
	if _first != null && GuestTier.full(RunSession.local_player()):
		var _stash:PackedStringArray = home_base_resource.stash_inventory
		var _at:int = _stash.find(_first.resource_name)
		if _at >= 0:
			_stash.remove_at(_at)
		home_base_resource.stash_inventory = _stash
		home_base_resource.save_resource()
	_departed = true
	# a start room's FreshStart empties the inventory and hands this over instead
	# (NetPlayers clears it once we're there if no FreshStart took it)
	home_base_resource.loadout = _first.resource_name if _first != null else ""
	var _carried:Array[ItemResource] = []
	if _first != null:
		_carried.append(_first)
	weapon_inventory.set_list(_carried)
	weapon_inventory.set_selected(0)
	if inventory_grid != null:
		inventory_grid.clear_weapons()

func _on_tree_exiting()->void:
	if weapon_inventory.updated.is_connected(queue_save):
		weapon_inventory.updated.disconnect(queue_save)
	if inventory_grid != null && inventory_grid.changed_cells.is_connected(queue_save):
		inventory_grid.changed_cells.disconnect(queue_save)
	if chest_grid != null && chest_grid.changed_cells.is_connected(queue_save):
		chest_grid.changed_cells.disconnect(queue_save)
	if item_pickup_instance_resource.updated.is_connected(queue_save):
		item_pickup_instance_resource.updated.disconnect(queue_save)
	var _parent:Node = item_pickup_instance_resource.parent_reference_resource.node
	if _parent != null && _parent.child_entered_tree.is_connected(_on_room_child):
		_parent.child_entered_tree.disconnect(_on_room_child)
		_parent.child_exiting_tree.disconnect(_on_room_child)
	if !_departed:
		save_state()
