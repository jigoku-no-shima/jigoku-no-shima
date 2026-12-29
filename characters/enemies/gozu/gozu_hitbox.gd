## His blows stop at a standing pillar. The hero is hit after all if he comes out from behind it before they end
extends HitboxComponent

var _behind: Array[HurtboxComponent] = []

func activate() -> void:
	_behind.clear()
	super()

func deactivate() -> void:
	_behind.clear()
	super()

func _physics_process(_delta: float) -> void:
	for box in _behind.duplicate():
		if not is_instance_valid(box):
			_behind.erase(box)
		elif not owner.blow_stopped and owner.stopping_pillar(box.global_position) == null:
			_behind.erase(box)
			if monitoring and overlaps_area(box):
				super._on_area_entered(box)

func _on_area_entered(area: Area3D) -> void:
	if area is HurtboxComponent and area.owner is Player and area not in _targets_hit:
		var pillar: Node3D = owner.stopping_pillar(area.global_position)
		if owner.blow_stopped:
			return
		if pillar != null:
			if area not in _behind:
				_behind.append(area)
				owner.strike_stone(pillar, owner.global_position, 1.0)
			return
	super(area)
