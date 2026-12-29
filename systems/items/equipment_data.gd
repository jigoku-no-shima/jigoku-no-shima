class_name EquipmentData
extends ItemData

@export_custom(PROPERTY_HINT_ENUM, "right_hand,left_hand,both_hands,head,chest,legs,feet,waist_right") var slot: StringName = &"right_hand"
@export_custom(PROPERTY_HINT_ENUM, "slot,right_hand,left_hand,head,waist_right,waist_left") var attach_point: StringName = &"slot"
@export var modifiers: Array[StatModifier] = []
@export var parry_window: float = 0.0
## Share of a hit (0 to 1) that gets through while blocking with this shield. Below 0 uses the player's
@export var block_damage_multiplier: float = -1.0
## Plays when a hit lands on the guard (or is parried) while this shield is held
@export var block_sound: AudioStream
## Worn, enemies leave the player alone and the player can't hurt them
@export var calms_enemies: bool = false

@export_group("Weapon")
@export var attack_anim: StringName = &""
@export var attack_duration: float = 0.0
@export var attack_hit_start: float = 0.0
@export var attack_hit_end: float = 0.0
## Stamina each swing costs. Below 0 uses the player's attack_stamina_cost
@export var attack_stamina_cost: float = -1.0

@export var hold_anim: StringName = &""
@export var block_anim: StringName = &""
@export var draw_time: float = 0.0
@export var swing_sound: AudioStream
@export var swing_sound_peak: float = 0.0
@export var hit_sound: AudioStream
@export var combo: Array[AttackStep] = []
@export var slash: SlashStyle
@export var pair: bool = false

@export_group("Grip")
@export var grip_offset: Vector3 = Vector3.ZERO
@export var grip_rotation: Vector3 = Vector3.ZERO
