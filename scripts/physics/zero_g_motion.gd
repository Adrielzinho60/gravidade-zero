## Integração da velocidade sem gravidade.
extends RefCounted


## Retorna a nova velocidade. O freio tem prioridade sobre o propulsor.
static func step(velocity: Vector2, facing: Vector2, thrust: float, brake: bool, config: PhysicsConfig, delta: float) -> Vector2:
	if brake:
		return velocity.move_toward(Vector2.ZERO, config.brake_deceleration * delta)
	if thrust > 0.0:
		return (velocity + facing * config.thrust_acceleration * thrust * delta).limit_length(config.max_speed)
	return velocity.move_toward(Vector2.ZERO, config.drag * delta)
