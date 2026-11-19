class_name CombatStats
extends Node
@export var max_health: float = 100.0
@export var max_posture: float = 100.0
@export var parry_window: float = 0.16
@export var parry_pressure: float = 34.0
@export var recovery_rate: float = 7.0
var health: float = 100.0
var posture: float = 0.0
var quiet: float = 0.0
func recover(dt: float) -> void:
 quiet += dt
 if quiet > 2.0:
  posture = maxf(0.0, posture - recovery_rate * dt)
func pressure(amount: float) -> bool:
 quiet = 0.0
 posture = minf(max_posture, posture + amount)
 return posture >= max_posture
