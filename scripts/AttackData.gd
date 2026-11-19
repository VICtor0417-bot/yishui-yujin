class_name AttackData
extends Resource
@export var windup: float = 0.45
@export var active: float = 0.12
@export var recovery: float = 0.5
@export var reach: float = 135.0
@export var damage: float = 12.0
@export var pressure: float = 18.0

# Recovery offsets measured after the active phase. Values remain per-attack tunable.
@export var combo_after: float = 0.05
@export var guard_after: float = 0.03
@export var dodge_after: float = 0.0
@export var hitstop: float = 0.045
@export var knockback_force: float = 150.0
