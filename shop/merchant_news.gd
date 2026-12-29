extends Node

const MARKER_HEIGHT := 1.3
const MARKER_PIXEL_SIZE := 0.00013
const MARKER_FRONT := 1.05
const BOB_HEIGHT := 0.08
const BOB_TIME := 0.8

var _coin: Texture2D
var _merchants: Dictionary[StringName, NPC] = {}
var _markers: Dictionary[StringName, Sprite3D] = {}
var _known: Dictionary[StringName, Array] = {}
var _unseen: Array[StringName] = []
var _check_queued := false
var _quiet := false

func _init(coin: Texture2D) -> void:
	name = &"MerchantNews"
	_coin = coin

func _ready() -> void:
	for node in get_tree().get_nodes_in_group(NPC.GROUP):
		var npc := node as NPC
		if npc != null and npc.shop_stock != null and npc.npc_id != &"":
			_merchants[npc.npc_id] = npc
			_markers[npc.npc_id] = _add_marker(npc)
			npc.shop_opened.connect(func() -> void: _unseen.erase(npc.npc_id))
	for node in get_tree().get_nodes_in_group(LockOnComponent.GROUP):
		if node is ArenaBoss:
			node.beaten.connect(_queue_check)
	Missions.changed.connect(_queue_check)
	_quiet = true
	_check()
	Save.register("merchant_news", self)

func _process(_delta: float) -> void:
	for id in _markers:
		_markers[id].visible = id in _unseen and not Dialogue.active

func save_state() -> Dictionary:
	return {"unseen": _unseen.map(func(id: StringName) -> String: return String(id))}

func load_state(data: Dictionary) -> void:
	_unseen.clear()
	var unseen: Variant = data.get("unseen", [])
	if not (unseen is Array):
		push_error("MerchantNews.load_state: unseen is not a list")
		unseen = []
	for id in unseen:
		if _merchants.has(StringName(str(id))):
			_unseen.append(StringName(str(id)))
	_quiet = true
	_queue_check()

func _queue_check() -> void:
	if not _check_queued:
		_check_queued = true
		_check.call_deferred()

func _check() -> void:
	_check_queued = false
	var opened: Array[String] = []
	var stocked: Array[String] = []
	for id in _merchants:
		var npc := _merchants[id]
		var known: Array = _known.get(id, [])
		var now := _unlocked(npc)
		if not _quiet and now.any(func(key: String) -> bool: return key not in known):
			if known.is_empty():
				opened.append("%s's shop is open" % npc.display_name)
			else:
				stocked.append("%s's" % npc.display_name)
			if not id in _unseen:
				_unseen.append(id)
		_known[id] = now
	_quiet = false
	if not stocked.is_empty():
		opened.append("New wares at %s" % " and ".join(stocked))
	if not opened.is_empty():
		Missions.news("   \u00b7   ".join(opened))

func _unlocked(npc: NPC) -> Array[String]:
	var keys: Array[String] = []
	if npc.is_shop_closed():
		return keys
	for row in npc.shop_stock.sell_rows():
		keys.append("sells/%s" % (row["item"] as ItemData).id)
	for row in npc.shop_stock.buy_rows():
		keys.append("buys/%s" % (row["item"] as ItemData).id)
	return keys

func _add_marker(npc: NPC) -> Sprite3D:
	var marker := Sprite3D.new()
	marker.name = &"ShopMarker"
	marker.texture = _coin
	marker.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.fixed_size = true
	marker.pixel_size = MARKER_PIXEL_SIZE
	marker.position = Vector3(0.0, MARKER_HEIGHT, MARKER_FRONT)
	marker.visible = false
	npc.add_child(marker)
	var bob := marker.create_tween().set_loops().set_trans(Tween.TRANS_SINE)
	bob.tween_property(marker, ^"position:y", MARKER_HEIGHT + BOB_HEIGHT, BOB_TIME)
	bob.tween_property(marker, ^"position:y", MARKER_HEIGHT, BOB_TIME)
	return marker
