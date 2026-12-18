class_name NpcActor2D
extends CharacterBody2D
## NpcActor2D — Friendly Guild NPC living in player's village or starter clearing, opening shop on interact (v4.0).

var npc_id: String = "npc_guide_lyra"
var npc_name: String = "Lyra the Archivist"
var shop_items: Array = []
var home_pos: Vector2 = Vector2.ZERO
var _wander_timer: float = 1.5
var _wander_dir: Vector2 = Vector2.ZERO
var _sprite: Sprite2D = null


func setup(def: Dictionary, world_pos: Vector2) -> void:
	npc_id = str(def.get("id", "npc_guide_lyra"))
	npc_name = str(def.get("name", "Guild NPC"))
	shop_items = (def.get("shop", []) as Array).duplicate()
	home_pos = world_pos
	position = world_pos


func _ready() -> void:
	add_to_group("npcs")
	collision_layer = 8; collision_mask = 1
	var cs: CollisionShape2D = CollisionShape2D.new()
	var c: CircleShape2D = CircleShape2D.new()
	c.radius = 5.0
	cs.shape = c
	add_child(cs)

	_sprite = Sprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var gd: Node = get_node_or_null("/root/GameData")
	var def: Dictionary = (gd.get("npcs_by_id") as Dictionary).get(npc_id, {}) as Dictionary if gd != null else {}
	var sp: String = str(def.get("sprite", "res://assets/sprites/icons/ico_ui_npcs.png"))
	if ResourceLoader.exists(sp):
		var tex: Texture2D = load(sp) as Texture2D
		_sprite.texture = tex
		if tex != null and tex.get_width() >= 128:
			_sprite.hframes = 4; _sprite.vframes = 4; _sprite.scale = Vector2(0.38, 0.38)
		else:
			_sprite.scale = Vector2(0.50, 0.50)
	_sprite.offset = Vector2(0.0, -14.0)
	add_child(_sprite)

	var lbl: Label = Label.new()
	lbl.text = npc_name
	lbl.position = Vector2(-46, -26)
	lbl.custom_minimum_size = Vector2(204, 20)
	lbl.scale = Vector2(0.45, 0.45)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.95, 0.76))
	lbl.add_theme_color_override("font_outline_color", Color(0.06, 0.05, 0.10, 0.96))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.z_index = 20
	add_child(lbl)


func _physics_process(delta: float) -> void:
	_wander_timer -= delta
	if _wander_timer <= 0.0:
		_wander_timer = randf_range(1.6, 3.8)
		if position.distance_to(home_pos) > 48.0:
			_wander_dir = (home_pos - position).normalized()
		else:
			_wander_dir = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized() if randf() < 0.45 else Vector2.ZERO
	velocity = _wander_dir * 20.0
	move_and_slide()


func interact() -> void:
	var eb: Node = get_node_or_null("/root/EventBus")
	if eb != null:
		var ad: Node = get_node_or_null("/root/AudioDirector")
		if ad != null: ad.call("play", "npc_talk")
		eb.emit_signal(&"open_shop_requested", npc_id, npc_name, shop_items)
