extends Area3D

@export var prompt_text: String = "Press T to talk"

@onready var player: Player = get_parent()

var _nearby: Array[Node3D] = []


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	Dialogue.choice_made.connect(_on_dialogue_closed)

func _on_dialogue_closed(_index: int) -> void:
	await get_tree().process_frame
	_update_prompt()
	
func _on_body_entered(body: Node3D) -> void:
	if body == player:
		return
	if not body.has_method("start_dialogue"):
		return
	if body in _nearby:
		return
	_nearby.append(body)
	_update_prompt()


func _on_body_exited(body: Node3D) -> void:
	if body in _nearby:
		_nearby.erase(body)
		_update_prompt()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("interact"):
		return
	if Dialogue.active:
		return

	var target := _closest()
	if target == null:
		return

	hide_prompt_now()
	target.start_dialogue(player)
	get_viewport().set_input_as_handled()


func hide_prompt_now() -> void:
	Dialogue.hide_prompt()


func _update_prompt() -> void:
	_prune()
	if _nearby.is_empty() or Dialogue.active:
		Dialogue.hide_prompt()
	else:
		Dialogue.show_prompt(prompt_text)


func _prune() -> void:
	for i in range(_nearby.size() - 1, -1, -1):
		if not is_instance_valid(_nearby[i]):
			_nearby.remove_at(i)


func _closest() -> Node3D:
	_prune()
	var best: Node3D = null
	var best_distance := INF
	for node in _nearby:
		var distance: float = player.global_position.distance_squared_to(node.global_position)
		if distance < best_distance:
			best_distance = distance
			best = node
	return best
