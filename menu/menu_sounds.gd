extends AudioStreamPlayer

enum Cue { NONE, MOVE, CONFIRM, BACK, HUSH }

const HOVER_DELAY_MSEC := 100

@export var move_sound: AudioStream
@export var confirm_sound: AudioStream
@export var back_sound: AudioStream

var _cue := Cue.NONE
var _lit: Control
var _hover_from_msec := 0


func _ready() -> void:
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	get_tree().node_added.connect(_on_node_added)


func move() -> void:
	_ask(Cue.MOVE)


func confirm() -> void:
	_ask(Cue.CONFIRM)


func back() -> void:
	_ask(Cue.BACK)


func hush() -> void:
	_ask(Cue.HUSH)


func _ask(cue: Cue) -> void:
	if _cue == Cue.NONE:
		_play_cue.call_deferred()
	if cue > _cue:
		_cue = cue


func _play_cue() -> void:
	var cue := _cue
	_cue = Cue.NONE
	if cue != Cue.MOVE:
		delay_hover()
	var sound: AudioStream = {Cue.MOVE: move_sound, Cue.CONFIRM: confirm_sound, Cue.BACK: back_sound}.get(cue)
	if sound == null:
		return
	stream = sound
	play()


func delay_hover() -> void:
	_hover_from_msec = Time.get_ticks_msec() + HOVER_DELAY_MSEC


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		if not node.pressed.is_connected(_on_pressed):
			node.pressed.connect(_on_pressed.bind(node))
			node.mouse_entered.connect(_on_hovered.bind(node))
			node.mouse_exited.connect(_on_mouse_exited.bind(node))
			node.focus_exited.connect(_on_focus_exited.bind(node))
	elif node is Window:
		if not node.gui_focus_changed.is_connected(_on_focus_changed):
			node.gui_focus_changed.connect(_on_focus_changed)
			if node is AcceptDialog:
				node.canceled.connect(back)
	elif (node is Control or node is CanvasLayer) and node.has_method(&"open") and not node.is_node_ready():
		node.ready.connect(_watch_screen.bind(node), CONNECT_ONE_SHOT)


func _watch_screen(screen: Node) -> void:
	screen.visibility_changed.connect(_on_screen_toggled.bind(screen))


func _on_screen_toggled(screen: Node) -> void:
	if screen.visible:
		delay_hover()
	else:
		back()


func _on_pressed(button: BaseButton) -> void:
	if not button is InventorySlot:
		confirm()


func _on_hovered(button: BaseButton) -> void:
	if button.disabled:
		return
	if Time.get_ticks_msec() < _hover_from_msec:
		_lit = button
	else:
		_light(button)


func _on_focus_changed(control: Control) -> void:
	if Input.is_anything_pressed():
		_light(control)
	else:
		_lit = control


func _light(control: Control) -> void:
	if control == _lit:
		return
	_lit = control
	move()


func _on_mouse_exited(button: BaseButton) -> void:
	if button == _lit and not button.has_focus():
		_lit = null


func _on_focus_exited(button: BaseButton) -> void:
	if button == _lit and not button.is_hovered():
		_lit = null
