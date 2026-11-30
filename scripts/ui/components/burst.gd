class_name Burst
extends RefCounted
## One-shot particle bursts for rewards and celebrations.


static func spawn(parent: Node, at: Vector2, color: Color, amount: int = 24, speed: float = 380.0) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.amount = amount
	p.one_shot = true
	p.explosiveness = 0.95
	p.lifetime = 0.9
	p.direction = Vector2.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector2(0, 700)
	p.scale_amount_min = 5.0
	p.scale_amount_max = 11.0
	p.angular_velocity_min = -360.0
	p.angular_velocity_max = 360.0
	var ramp := Gradient.new()
	ramp.set_color(0, color.lightened(0.3))
	ramp.set_color(1, Color(color, 0.0))
	p.color_ramp = ramp
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
