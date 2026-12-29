extends Node3D

const Chain := preload("res://characters/enemies/gozu/gozu_chain.gd")
const Cage := preload("res://characters/enemies/gozu/gozu_cage.gd")
const Fallen := preload("res://characters/enemies/gozu/gozu_fallen.gd")
const THICK := 1.7
const SAG := 1.5

var _boss: GozuBoss
var _spans: Array[Dictionary] = []
var _pull := 0.0

func _init(boss: GozuBoss) -> void:
	_boss = boss
	top_level = true

func string_up() -> void:
	for i in _boss.cages.size() - 1:
		var chain := Chain.new()
		chain.layers = GozuBoss.BODY_LAYER
		chain.thick = THICK
		add_child(chain)
		_spans.append({"a": _boss.cages[i], "b": _boss.cages[i + 1], "chain": chain, "fallen": null, "up": null})
	_lay()

func pull(amount: float) -> void:
	if not is_equal_approx(amount, _pull):
		_pull = amount
		_lay()

func _lay() -> void:
	for span in _spans:
		if span["chain"].visible:
			(span["chain"] as Chain).span((span["a"] as Cage).roof(), (span["b"] as Cage).roof(), SAG * (1.0 - _pull))

func tear(cage: Node3D) -> void:
	for span in _spans:
		if cage != span["a"] and cage != span["b"]:
			continue
		var other: Cage = span["b"] if cage == span["a"] else span["a"]
		if span["chain"].visible:
			span["chain"].hide()
			span["fallen"] = Fallen.drop(_boss, other.roof(), (cage as Cage).roof(), THICK, SAG * 0.3)
			span["up"] = other
		elif span["up"] == cage and is_instance_valid(span["fallen"]):
			span["fallen"].let_go()

func mend() -> void:
	for span in _spans:
		if is_instance_valid(span["fallen"]):
			span["fallen"].queue_free()
		span["fallen"] = null
		span["up"] = null
		span["chain"].show()
	_pull = 0.0
	_lay()
