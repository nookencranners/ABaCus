extends Node2D

const BLOCK_1_SCENE: PackedScene = preload("res://scenes/blocks/block_1_one_unit.tscn")
const BLOCK_10_SCENE: PackedScene = preload("res://scenes/blocks/block_10_ten_unit.tscn")
const BLOCK_100_SCENE: PackedScene = preload("res://scenes/blocks/block_100_hundred_unit.tscn")

const BLOCK_PALETTE: Array[Color] = [
	Color("FF4E4E"),
	Color("FF9D4E"),
	Color("F9FF4E"),
	Color("6BFF4E"),
	Color("4EFFD7"),
	Color("4EB0FF"),
	Color("4E5CFF"),
	Color("744EFF"),
	Color("BF4EFF"),
	Color("FF4EB1"),
]

var _color_index_1: int = 9
var _color_index_10: int = 9
var _color_index_100: int = 9

enum Mode { PRACTICE, REAL }
enum Tier { TIER_10, TIER_100, TIER_1000 }

var current_mode: Mode = Mode.PRACTICE
var current_tier: Tier = Tier.TIER_10
var target_number: int = 0
var current_total: int = 0
var attempts: int = 0

var _block_1_total: int = 0
var _block_10_total: int = 0
var _block_100_total: int = 0

var _feedback_token: int = 0

var _pending_pressed_blocks: Array[Area2D] =[]
var active_dragged_block: Area2D = null

@onready var blocks_container: Node2D = $PlayArea/BlocksContainer
@onready var spawn_point1: Marker2D = $PlayArea/Spawnpoint1
@onready var spawn_point10: Marker2D = $PlayArea/Spawnpoint10
@onready var spawn_point100: Marker2D = $PlayArea/Spawnpoint100

@onready var spawn_1_button: Button = $UILayer/SpawnerBar/Spawn1Button
@onready var spawn_10_button: Button = $UILayer/SpawnerBar/Spawn10Button
@onready var spawn_100_button: Button = $UILayer/SpawnerBar/Spawn100Button

@onready var mode_button: Button = $UILayer/TopBar/ModeButton
@onready var tier_button: Button = $UILayer/TopBar/TierButton
@onready var total_label: Label = $UILayer/TopBar/CurrentTotalLabel

@onready var clear_button: Button = $UILayer/BottomBar/ClearButton
@onready var check_button: Button = $UILayer/BottomBar/CheckButton

@onready var target_label: Label = $UILayer/TargetLabel
@onready var feedback_label: Label = $UILayer/FeedbackLabel

@onready var trash_area: Area2D = $UILayer/TrashArea
@onready var trash_visual: CanvasItem = $UILayer/TrashArea/TrashVisual

@onready var top_bar: Container = $UILayer/TopBar
@onready var spawner_bar: Container = $UILayer/SpawnerBar
@onready var bottom_bar: Container = $UILayer/BottomBar

@onready var side_bar: Control = $UILayer/SideBar
@onready var side_bar_color: ColorRect = $UILayer/SideBar/ColorRect
@onready var sidebar_area: Area2D = $UILayer/SideBar/SidebarArea
@onready var sidebar_collision: CollisionShape2D = $UILayer/SideBar/SidebarArea/SidebarColl

const SIDEBAR_WIDTH: float = 180.0
const SIDEBAR_PUSH_MARGIN: float = 8.0

const TRASH_NORMAL_COLOR := Color(1.0, 0.55, 0.55, 0.4)
const TRASH_HOVER_COLOR := Color(1.0, 0.302, 0.302, 1.0)

const BAR_MARGIN: Vector2 = Vector2(12.0, 12.0)
const TRASH_MARGIN: Vector2 = Vector2(112.0, 36.0)
const TARGET_TOP_MARGIN: float = 24.0
const FEEDBACK_BOTTOM_MARGIN: float = 24.0
const EDGE_SHADOW_THICKNESS: float = 160.0

const FEEDBACK_FADE_DURATION: float = 0.5

var default_feedback_pos: Vector2 = Vector2.ZERO
var default_target_pos: Vector2 = Vector2.ZERO
var _feedback_tween: Tween
var _feedback_centered: bool = false

func _ready() -> void:
	if not get_viewport().size_changed.is_connected(_update_positions):
		get_viewport().size_changed.connect(_update_positions)
	_apply_tier_rules()
	_start_round()
	await get_tree().process_frame
	_update_positions()

func _process(delta: float) -> void:
	_recalculate_total()
	_update_trash_highlight()
	_push_blocks_out_of_sidebar()


func _get_max_number() -> int:
	match current_tier:
		Tier.TIER_10:
			return 10
		Tier.TIER_100:
			return 100
		Tier.TIER_1000:
			return 1000
	return 10

func _apply_tier_rules() -> void:
	match current_tier:
		Tier.TIER_10:
			tier_button.text = "Range: 0-10"
			spawn_10_button.visible = false
			spawn_100_button.visible = false
		Tier.TIER_100:
			tier_button.text = "Range: 0-100"
			spawn_10_button.visible = true
			spawn_100_button.visible = false
		Tier.TIER_1000:
			tier_button.text = "Range: 0-1000"
			spawn_10_button.visible = true
			spawn_100_button.visible = true


func _start_round() -> void:
	_clear_blocks()
	attempts = 0
	
	if current_mode == Mode.PRACTICE:
		mode_button.text = "Mode: Practice"
		target_label.text = "Practice: Count the Blocks"
		check_button.visible = false
		_show_feedback("Explore Numbers by Adding Blocks!", false)
	else:
		mode_button.text = "Mode: Game"
		target_number = randi_range(0, _get_max_number())
		target_label.text = "Make: " + str(target_number)
		check_button.visible = true
		_show_feedback("Build " + str(target_number) + " using the Blocks!", false)
	
	_update_positions()
	target_label.reset_size()

func _spawn_block(scene: PackedScene, color_index: int, origin: Marker2D, offset_mult: int) -> void:	
	if current_mode == Mode.REAL and current_total >= _get_max_number():
		return
	
	else:
		var block := scene.instantiate() as Area2D
		var base_pos: Vector2 = origin.global_position if origin else spawn_point1.global_position
		
		var sprite: Sprite2D = block.get_node_or_null("BlockSprite") as Sprite2D
		sprite.modulate = BLOCK_PALETTE[color_index % 10]
		
		var offset_step := offset_mult % 5
		block.global_position = base_pos + Vector2(offset_step * 24.0, offset_step * 12.0)
		
		if block.has_signal("block_pressed"):
			block.block_pressed.connect(_on_block_pressed)
		if block.has_signal("block_released"):
			block.block_released.connect(_on_block_released)
		
		blocks_container.add_child(block)
		_recalculate_total()

func _on_block_pressed(block: Area2D) -> void:
	if active_dragged_block != null:
		return
	
	if _pending_pressed_blocks.is_empty():
		_pending_pressed_blocks.append(block)
		call_deferred("_resolve_top_block_drag")
	else:
		_pending_pressed_blocks.append(block)

func _resolve_top_block_drag() -> void:
	if _pending_pressed_blocks.is_empty():
		return
	
	var top_block: Area2D = _pending_pressed_blocks[0]
	var highest_idx: int = top_block.get_index()
	
	for candidate in _pending_pressed_blocks:
		var idx: int = candidate.get_index()
		if idx > highest_idx:
			highest_idx = idx
			top_block = candidate
	
	_pending_pressed_blocks.clear()
	
	blocks_container.move_child(top_block, blocks_container.get_child_count() - 1)
	active_dragged_block = top_block
	if top_block.has_method("_start_drag_at"):
		top_block._start_drag_at(get_global_mouse_position())

func _on_block_released(block: Area2D) -> void:
	var dropped_on_trash := (block == active_dragged_block) and _is_pointer_over_trash()
	
	if block == active_dragged_block:
		active_dragged_block = null
	
	if dropped_on_trash and is_instance_valid(block):
		block.queue_free()
		await get_tree().process_frame

func _recalculate_total() -> void:
	var total := 0
	for child in blocks_container.get_children():
		if "unit_val" in child:
			total += child.unit_val
	current_total = total
	total_label.text = "Total: " + str(current_total)

func _clear_blocks() -> void:
	for child in blocks_container.get_children():
		child.queue_free()
	current_total = 0
	total_label.text = "Total: 0"
	_block_1_total = 0
	_block_10_total = 0
	_block_100_total = 0




func _update_trash_highlight() -> void:
	if trash_visual == null:
		return
	
	var hovering_trash := active_dragged_block != null and _is_pointer_over_trash()
	
	if hovering_trash:
		trash_visual.modulate = TRASH_HOVER_COLOR
	else:
		trash_visual.modulate = TRASH_NORMAL_COLOR

func _is_pointer_over_trash() -> bool:
	if trash_area == null:
		return false
	
	var shape_node := trash_area.get_node_or_null("TrashCollision") as CollisionShape2D
	if shape_node == null or shape_node.shape == null:
		return false
	
	var local_point: Vector2 = shape_node.to_local(get_global_mouse_position())
	
	if shape_node.shape is RectangleShape2D:
		var rect_shape := shape_node.shape as RectangleShape2D
		var half_size: Vector2 = rect_shape.size * 0.5
		return abs(local_point.x) <= half_size.x and abs(local_point.y) <= half_size.y
	
	if shape_node.shape is CircleShape2D:
		var circle_shape := shape_node.shape as CircleShape2D
		return local_point.length() <= circle_shape.radius
	
	return false

# ---- LABEL FUNCTIONS ----

# --- POSITIONING FUNCTIONS ---

func _get_trash_pos() -> Vector2:
	var vp_size: Vector2 = get_viewport_rect().size
	return vp_size - TRASH_MARGIN

func _get_top_center_pos() -> Vector2:
	target_label.reset_size()
	var vp_size: Vector2 = get_viewport_rect().size
	var x: float = ((vp_size.x - target_label.size.x) * 0.5) + (SIDEBAR_WIDTH * 0.2)
	return Vector2(x, TARGET_TOP_MARGIN)

func _get_bottom_center_pos() -> Vector2:
	feedback_label.reset_size()
	var vp_size: Vector2 = get_viewport_rect().size
	var x: float = ((vp_size.x - feedback_label.size.x) * 0.5) + (SIDEBAR_WIDTH * 0.2)
	var y: float = vp_size.y - feedback_label.size.y - FEEDBACK_BOTTOM_MARGIN
	return Vector2(x, y)

func _get_screen_center_pos(control: Control) -> Vector2:
	control.reset_size()
	var vp_size: Vector2 = get_viewport_rect().size
	return (vp_size - control.size) * 0.5

func _get_top_bar_pos() -> Vector2:
	if not top_bar:
		return Vector2.ZERO
	var vp_size: Vector2 = get_viewport_rect().size
	return Vector2(BAR_MARGIN.x, BAR_MARGIN.y)

func _get_spawner_bar_pos() -> Vector2:
	if not spawner_bar:
		return Vector2.ZERO
	var vp_size: Vector2 = get_viewport_rect().size
	var y: float = (vp_size.y - spawner_bar.size.y) * 0.5
	return Vector2(BAR_MARGIN.x, y)

func _get_bottom_bar_pos() -> Vector2:
	if not bottom_bar:
		return Vector2.ZERO
	var vp_size: Vector2 = get_viewport_rect().size
	var y: float = vp_size.y - bottom_bar.size.y - BAR_MARGIN.y
	return Vector2(BAR_MARGIN.x, y)

func _update_positions() -> void:
	_update_spawnpoints()
	
	if top_bar:
		top_bar.position = _get_top_bar_pos()

	if spawner_bar:
		spawner_bar.position = _get_spawner_bar_pos()

	if bottom_bar:
		bottom_bar.position = _get_bottom_bar_pos()
	
	if trash_area:
		trash_area.position = _get_trash_pos()

	if target_label:
		default_target_pos = _get_top_center_pos()
		target_label.position = default_target_pos

	if feedback_label:
		default_feedback_pos = _get_bottom_center_pos()
		if feedback_label.visible and _feedback_centered:
			feedback_label.position = _get_screen_center_pos(feedback_label)
		else:
			feedback_label.position = default_feedback_pos
	
	_update_sidebar()

func _update_spawnpoints() -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	if spawn_point1:
		spawn_point1.position = Vector2(vp_size.x * 0.28, vp_size.y * 0.22)
	if spawn_point10:
		spawn_point10.position = Vector2(vp_size.x * 0.38, vp_size.y * 0.22)
	if spawn_point100:
		spawn_point100.position = Vector2(vp_size.x * 0.28, vp_size.y * 0.34)

func _update_sidebar() -> void:
	var vp_size: Vector2 = get_viewport_rect().size
	if side_bar:
		side_bar.position = Vector2.ZERO
		side_bar.size = Vector2(SIDEBAR_WIDTH, vp_size.y)
	
	if side_bar_color:
		side_bar_color.position = Vector2.ZERO
		side_bar_color.size = Vector2(SIDEBAR_WIDTH, vp_size.y)
	
	if sidebar_area:
		sidebar_area.position = Vector2.ZERO
	
	if sidebar_collision:
		if sidebar_collision.shape == null:
			sidebar_collision.shape = RectangleShape2D.new()
		if sidebar_collision.shape is RectangleShape2D:
			var rect_shape := sidebar_collision.shape as RectangleShape2D
			rect_shape.size = Vector2(SIDEBAR_WIDTH, vp_size.y)
			sidebar_collision.position = Vector2(SIDEBAR_WIDTH * 0.5, vp_size.y * 0.5)

func _push_blocks_out_of_sidebar() -> void:
	var min_x: float = SIDEBAR_WIDTH + SIDEBAR_PUSH_MARGIN
	var vp_size: Vector2 = get_viewport_rect().size
	
	for child in blocks_container.get_children():
		var block := child as Node2D
		if block == null or not is_instance_valid(block):
			continue
	
		var block_size: Vector2 = _get_block_size(block)
		var max_x: float = maxf(min_x, vp_size.x - SIDEBAR_PUSH_MARGIN - block_size.x)
		var max_y: float = maxf(0.0, vp_size.y - SIDEBAR_PUSH_MARGIN - block_size.y)
	
		if block.global_position.x < min_x:
			block.global_position.x = min_x
		elif block.global_position.x > max_x:
			block.global_position.x = max_x
	
		if block.global_position.y < SIDEBAR_PUSH_MARGIN:
			block.global_position.y = SIDEBAR_PUSH_MARGIN
		elif block.global_position.y > max_y:
			block.global_position.y = max_y

func _get_block_size(block: Node2D) -> Vector2:
	var sprite := block.get_node_or_null("BlockSprite") as Sprite2D
	if sprite and sprite.texture:
		return sprite.texture.get_size() * sprite.global_scale.abs()
	
	return Vector2.ZERO

# --- TARGET LABEL FUNCTIONS ---

# --- FEEDBACK LABEL FUNCTIONS ---

func _show_feedback(message: String, center_screen: bool = false, color: Color = Color.WHITE, auto_hide_sec: float = 0.0) -> void:
	_feedback_token += 1
	var current_tokens: int = _feedback_token
	
	if _feedback_tween and _feedback_tween.is_valid():
		_feedback_tween.kill()
	
	_feedback_centered = center_screen
	
	var target_color: Color = color
	target_color.a = 1.0
	
	feedback_label.text = message
	feedback_label.modulate = target_color
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.visible = true
	_update_positions()
	
	if auto_hide_sec > 0.0:
		_feedback_tween = create_tween()
		_feedback_tween.tween_interval(auto_hide_sec)
		_feedback_tween.tween_property(feedback_label, "modulate:a", 0.0, FEEDBACK_FADE_DURATION) \
			.set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN)
		_feedback_tween.tween_callback(func():
			if current_tokens != _feedback_token:
				return
			_feedback_centered = false
			feedback_label.modulate = Color("ffffff00")
			feedback_label.text = _get_idle_feedback_text()
			_update_positions()
		)
		_feedback_tween.tween_property(feedback_label, "modulate:a", 1.0, 1.5) \
			.set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_OUT)

func _get_idle_feedback_text() -> String:
	if current_mode == Mode.PRACTICE:
		return "Explore numbers by adding blocks!"
	return "Make " + str(target_number) + " using the blocks!"


# ----- Button Signals Functions -----

# --- Top Bar Buttons ---

func _on_mode_button_pressed() -> void:
	if current_mode == Mode.PRACTICE:
		current_mode = Mode.REAL
	else:
		current_mode = Mode.PRACTICE
	_start_round()

func _on_tier_button_pressed() -> void:
	match current_tier:
		Tier.TIER_10:
			current_tier = Tier.TIER_100
		Tier.TIER_100:
			current_tier = Tier.TIER_1000
		Tier.TIER_1000:
			current_tier = Tier.TIER_10
	_apply_tier_rules()
	_start_round()


# --- Spawner Bar Buttons ---

func _on_spawn_1_button_pressed() -> void:
	if current_total > _get_max_number() - 1 and current_mode == Mode.REAL:
		_show_feedback("Placing this block will exceed the limit!\nTry removing some blocks first.", true, Color.INDIAN_RED, 2.0)
		return
	_color_index_1 += 1
	_spawn_block(BLOCK_1_SCENE, _color_index_1, spawn_point1, _block_1_total)
	_block_1_total += 1
	

func _on_spawn_10_button_pressed() -> void:
	if current_total > _get_max_number() - 10 and current_mode == Mode.REAL:
		_show_feedback("Placing this block will exceed the limit!\nTry removing some blocks first.", true, Color.INDIAN_RED, 2.0)
		return
	_color_index_10 += 1
	_spawn_block(BLOCK_10_SCENE, _color_index_10, spawn_point10, _block_10_total)
	_block_10_total += 1
	

func _on_spawn_100_button_pressed() -> void:
	if current_total > _get_max_number() - 100 and current_mode == Mode.REAL:
		_show_feedback("Placing this block will exceed the limit!\nTry removing some blocks first.", true, Color.INDIAN_RED, 2.0)
		return
	_color_index_100 += 1
	_spawn_block(BLOCK_100_SCENE, _color_index_100, spawn_point100, _block_100_total)
	_block_100_total += 1
	


# --- Bottom Bar Buttons ---

func _on_clear_button_pressed() -> void:
	_clear_blocks()
	_color_index_1 = 9
	_color_index_10 = 9
	_color_index_100 = 9
	_show_feedback(
		"Cleared all blocks.",
		false,
		Color.LIGHT_SEA_GREEN,
		2.0
	) 

func _on_check_button_pressed() -> void:
	if current_mode != Mode.REAL:
		return
	
	attempts += 1
	if current_total == target_number:
		_show_feedback(
			"Nice work! You built " + str(target_number) + " using the Blocks!",
			true,
			Color.LIGHT_SEA_GREEN,
			2.0
		) 
		await get_tree().create_timer(2.5).timeout
		_start_round()
	elif current_total > target_number:
		_show_feedback(
			"Oops! Too high (" + str(current_total) + ").\nTry clearing or removing some Blocks.",
			true,
			Color.INDIAN_RED,
			2.0
		)
	else:
		_show_feedback(
			"Not enough just yet (" + str(current_total) + ").\nKeep adding more Blocks!",
			true,
			Color.MEDIUM_ORCHID,
			2.0
		)
