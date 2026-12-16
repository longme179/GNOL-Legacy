class_name DroppedItem2D
extends Node2D
## DroppedItem2D — Physical Terraria-style loot drop with bounce & Magnet Band bonus pull (v4.8.0).

const MAGNET_RADIUS: float = 52.0
const PICKUP_RADIUS: float = 14.0
const MAGNET_SPEED: float = 190.0

var item_id: String = ""
var qty: int = 1
var _bob_t: float = 0.0
var _pickup_delay: float = 0.18
var _sprite: Sprite2D = null


func setup(world_pos: Vector2, p_item_id: String, p_qty: int = 1) -> void:
	position = world_pos + Vector2(randf_range(-5.0, 5.0), randf_range(-5.0, 5.0))
	item_id = p_item_id
	qty = maxi(1, p_qty)


func _ready() -> void:
	add_to_group("dropped_items")
	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(0.38, 0.38)
	var gd: Node = get_node_or_null("/root/GameData")
	if gd != null:
		_sprite.texture = gd.call("get_item_icon", item_id) as Texture2D
	add_child(_sprite)


func _process(delta: float) -> void:
	_bob_t += delta * 5.0
	if _sprite != null:
		_sprite.position.y = sin(_bob_t) * 2.0
	if _pickup_delay > 0.0:
		_pickup_delay -= delta
		return
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var player: Node2D = players[0] as Node2D
	if player == null:
		return
	var bonus_r: float = float(player.call("get_magnet_bonus")) if player.has_method("get_magnet_bonus") else 0.0
	var pull_r: float = MAGNET_RADIUS + bonus_r
	var pull_spd: float = 250.0 if bonus_r > 0.0 else MAGNET_SPEED
	var diff: Vector2 = player.global_position - global_position
	var dist: float = diff.length()
	if dist <= PICKUP_RADIUS:
		if player.has_method("pickup_item") and bool(player.call("pickup_item", item_id, qty)):
			queue_free()
	elif dist <= pull_r and dist > 0.01:
		global_position += (diff / dist) * pull_spd * delta
