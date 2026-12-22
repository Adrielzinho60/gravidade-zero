## Parâmetros de movimento em gravidade zero.
class_name PhysicsConfig
extends Resource

@export var thrust_acceleration := 110.0  ## px/s²
@export var thrust_ramp := 5.0  ## quanto da força total o propulsor ganha por segundo
@export var turn_speed := 12.0  ## rad/s
@export var max_speed := 120.0  ## px/s
@export var drag := 4.0  ## perda de velocidade sem comando, px/s²
@export var brake_deceleration := 130.0  ## px/s²
@export var bounce := 0.55  ## fração da velocidade mantida no ricochete
@export var impact_threshold := 30.0  ## impactos mais fracos não contam
