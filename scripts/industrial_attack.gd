extends Node2D

const ART := preload("res://scripts/enemy_effect_art.gd")

# All temporary attacks live in the run's Projectiles container and clear with it.
var source: CharacterBody2D
var target: CharacterBody2D
var spec: Dictionary = {}
var direction := Vector2.RIGHT
var age := 0.0
var tick := 0.0
var struck := false
var previous_radius := 0.0
var elapsed_active := 0.0
var beam_length := 0.0

static func beam_reach(origin: Node2D, aim: Vector2, reach: float) -> float:
	var start := origin.global_position
	var hit := origin.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(start, start + aim * reach, 1))
	return start.distance_to(hit.position) if not hit.is_empty() else reach

func blocked(from: Vector2, to: Vector2) -> bool:
	return not get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, 17)).is_empty()

func contains(point: Vector2) -> bool:
	var offset := point-global_position
	var radius := float(spec.get("radius",spec.get("reach",90)))
	var side_bias := int(spec.get("side_bias", 0))
	if side_bias != 0:
		var side_vec := Vector2(-direction.y, direction.x)
		if offset.dot(side_vec) * float(side_bias) < -10.0:
			return false
	match str(spec.kind):
		"cone":
			return offset.length() <= radius+13 and (offset.length() < 15 or offset.normalized().dot(direction) >= cos(deg_to_rad(float(spec.get("arc",90))*.5)))
		"ring":
			if bool(spec.get("full_sweep", false)):
				return offset.length() <= radius + 13
			var front := radius*clampf(elapsed_active/.45,0,1)
			return offset.length() <= front+17 and offset.length() >= previous_radius-17
		"pool", "mine":
			return offset.length() <= radius and (not spec.has("arc") or offset.normalized().dot(direction) >= cos(deg_to_rad(float(spec.arc)*.5)))
	return offset.length() <= radius+13

func _physics_process(delta: float) -> void:
	if not is_instance_valid(target) or not is_instance_valid(source) or source.health <= 0:
		queue_free()
		return
	age += delta
	queue_redraw()
	var delay := float(spec.get("delay",0))
	if age < delay:
		return
	elapsed_active = age-delay
	var kind := str(spec.kind)
	var duration := float(spec.get("duration",.5 if kind == "ring" else .2))
	if kind in ["shot","hook"]:
		if str(spec.get("bullet_style", "")) == "rocket" and is_instance_valid(target):
			var desired := global_position.direction_to(target.global_position).angle()
			var diff := angle_difference(direction.angle(), desired)
			direction = Vector2.from_angle(direction.angle() + clampf(diff, -1.6 * delta, 1.6 * delta))
		var proj_vel := float(spec.get("velocity", 525.0 if kind == "hook" else 210.0))
		var next := global_position + direction * proj_vel * delta
		var block_hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, next, 17))
		if not block_hit.is_empty():
			var hit_obj: Object = block_hit.get("collider")
			if hit_obj != null and hit_obj.has_method("consume_existence"):
				hit_obj.call("consume_existence", 1)
			queue_free()
			return
		if Geometry2D.get_closest_point_to_segment(target.global_position,global_position,next).distance_to(target.global_position) < 21:
			hit()
			queue_free()
		global_position = next
		var max_reach := maxf(float(spec.get("reach", 750.0)), 750.0)
		if elapsed_active * float(spec.get("velocity", 525.0 if kind == "hook" else 210.0)) >= max_reach:
			queue_free()
		return
	if elapsed_active > duration:
		queue_free()
		return
	tick -= delta
	if kind == "beam":
		if bool(spec.get("follow_source", false)) and is_instance_valid(source):
			global_position = source.global_position
		var turn_rate := float(spec.get("turn_rate", 0.0))
		if turn_rate > 0.0 and is_instance_valid(target):
			var desired_ang := global_position.direction_to(target.global_position).angle()
			var step_ang := clampf(angle_difference(direction.angle(), desired_ang), -turn_rate * delta, turn_rate * delta)
			direction = Vector2.from_angle(direction.angle() + step_ang)
			if is_instance_valid(source):
				source.facing = direction
		var max_len := float(spec.get("reach", 520.0))
		beam_length = beam_reach(self, direction, max_len)
		var end_pt := global_position + direction * beam_length
		if Geometry2D.get_closest_point_to_segment(target.global_position, global_position, end_pt).distance_to(target.global_position) < 22.0:
			if spec.has("tick_interval"):
				if tick <= 0.0:
					hit()
					tick = float(spec.get("tick_interval", 0.25))
			elif not struck:
				hit()
		return
	if contains(target.global_position) and not blocked(global_position,target.global_position):
		if kind == "haze":
			target.apply_enemy_status("haze",.15,source)
		elif kind == "mine":
			hit()
			queue_free()
			return
		elif kind == "pool":
			if tick <= 0:
				hit()
				tick = 1.0
		elif not struck:
			hit()
	if kind == "ring":
		previous_radius = float(spec.get("reach",90))*clampf(elapsed_active/.45,0,1)

func _spawn_tesla_arc(from_pos: Vector2, to_pos: Vector2) -> void:
	var parent_node := get_parent()
	if parent_node == null:
		return
	var line := Line2D.new()
	var mid := from_pos.lerp(to_pos, 0.5) + from_pos.direction_to(to_pos).orthogonal() * 14.0
	line.points = PackedVector2Array([from_pos + Vector2(0, -24), mid + Vector2(0, -24), to_pos + Vector2(0, -24)])
	line.width = 6.0
	line.default_color = ART.INK
	var discharge := Line2D.new()
	discharge.points = line.points
	discharge.width = 3.4
	discharge.default_color = Color("79daea")
	line.add_child(discharge)
	parent_node.add_child(line)
	var tw := line.create_tween()
	tw.tween_property(line, "modulate:a", 0.0, 0.28)
	tw.tween_callback(line.queue_free)

func hit() -> void:
	struck = true
	var amount := float(spec.get("damage",0))
	var is_proj := str(spec.get("kind", "")) in ["shot", "hook", "beam"]
	var accepted: bool = target.take_damage(amount, source, is_proj)
	if not accepted:
		return
	if float(spec.get("tesla_buff_duration", 0.0)) > 0.0 and is_instance_valid(source) and source.get_parent() != null:
		var buff_dur := float(spec.get("tesla_buff_duration", 3.0))
		var buff_rad := float(spec.get("tesla_buff_radius", 280.0))
		for other in source.get_parent().get_children():
			if other is CharacterBody2D and other.health > 0 and (other.global_position.distance_to(global_position) <= buff_rad or other.global_position.distance_to(source.global_position) <= buff_rad):
				if other.get("buff_timer") != null:
					other.buff_timer = maxf(float(other.buff_timer), buff_dur)
				_spawn_tesla_arc(target.global_position, other.global_position)
	if spec.has("hit_window"):
		target.invulnerability = minf(target.invulnerability,float(spec.hit_window))
	var status := str(spec.get("status",""))
	if spec.kind == "hook" or status == "hook":
		source.hooked = true
		source.hook_timer = float(spec.get("hook_duration",4))
		if spec.get("auto_reel",false):
			target.apply_enemy_status("reel", 0.24, source, float(spec.get("distance", 60)))
	elif status == "steal":
		target.energy = maxf(0,target.energy-12)
	elif not status.is_empty():
		target.apply_enemy_status(status,float(spec.get("status_duration",3 if status in ["weaken","interference"] else 2)),source)
	if float(spec.get("push",0)) > 0:
		target.move_and_collide(direction*float(spec.push))

func _draw() -> void:
	var delay := float(spec.get("delay", 0))
	var warning := age < delay
	var tint := Color("ea9453") if warning else Color("ff6941")
	var status := str(spec.get("status", ""))
	var style := str(spec.get("bullet_style", "bullet"))
	if spec.kind == "hook":
		tint = Color("e5b36d")
	elif spec.kind == "shot":
		if style == "orb":
			tint = Color("ffc374")
		elif style in ["beam", "rail"]:
			tint = Color("ff3d20")
		elif style == "tesla":
			tint = Color("35aaff")
		elif style == "rocket":
			tint = Color("ff7846")
		elif status == "interference":
			tint = Color("c998ff")
		elif status == "weaken":
			tint = Color("a6e22e")
		elif status == "poison":
			tint = Color("88ee33")
	elif spec.kind in ["pool", "haze"]:
		tint = Color("9cdb62") if spec.kind == "pool" else Color("b5b0a4")
	var radius := float(spec.get("radius", spec.get("reach", 90)))
	if spec.kind == "shot":
		var head := Vector2(0, -22)
		var r := float(spec.get("bullet_radius", 5.0))
		draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.5))
		draw_circle(Vector2.ZERO, maxf(3.5, r * 0.8), Color(0.06, 0.05, 0.07, 0.4))
		draw_set_transform(Vector2.ZERO)
		ART.round_art(self,head,direction,style,r,tint)
	elif spec.kind == "hook":
		var tip := Vector2(0, -24)
		var origin_local := (source.global_position - global_position + Vector2(0, -24)) if is_instance_valid(source) else -direction * 30.0
		var segs := maxi(2, ceili(origin_local.distance_to(tip) / 10.0))
		for i in range(segs):
			var p0 := origin_local.lerp(tip, float(i) / float(segs))
			var p1 := origin_local.lerp(tip, float(i + 1) / float(segs))
			ART.stroke(self,p0,p1,ART.GOLD if i % 2 == 0 else Color("997e83"),2.8)
		var side := direction.orthogonal()
		draw_line(tip, tip + (-direction + side * 0.7).normalized() * 8.0, tint, 2.5, true)
		draw_line(tip, tip + (-direction - side * 0.7).normalized() * 8.0, tint, 2.5, true)
		draw_circle(tip, 3.5, Color("ffe2a3"))
	elif spec.kind == "beam":
		var b_len := beam_length if beam_length > 0.0 else radius
		var b_start := Vector2(0, -28) + direction * 20.0
		var b_end := Vector2(0, -28) + direction * b_len
		var outer_col := Color("35e0ff") if style == "siphon" else (Color("ff4422") if style == "eye_beam" else Color("fa3b25"))
		var inner_col := Color("d5f8ff") if style == "siphon" else Color("ffe0a5")
		if warning:
			draw_dashed_line(b_start,b_end,ART.GOLD,2.0,9.0,true,true)
			return
		ART.stroke(self,b_start,b_end,outer_col,8.0 if style == "eye_beam" else 11.0)
		draw_circle(b_end,6.5,outer_col,true,-1,true)
		draw_circle(b_end,3.0,inner_col,true,-1,true)
		draw_line(b_start, b_end, inner_col, 3.0, true)
		return
	elif spec.kind == "cone":
		var half := deg_to_rad(float(spec.get("arc", 90)) * 0.5)
		var is_flame := bool(spec.get("flame", false))
		if warning:
			return
		if not spec.get("whip_style", false):
			var emitter := direction * 53.0 + Vector2(0, -56) if is_flame else Vector2(0, -38)
			draw_set_transform(emitter)
			if is_flame:
				ART.sweep(self, direction.angle(), half, maxf(12.0, radius - 53.0), Color("ffba49"), true, elapsed_active)
			else:
				var progress := clampf(elapsed_active / maxf(0.01, float(spec.get("duration", 0.2))), 0.0, 1.0)
				var swing_angle := direction.angle() + lerpf(-half, half, progress) * 0.65
				ART.sweep(self, swing_angle, half * 0.35, radius, Color(Color("ffd399"), 1.0 - progress), false, elapsed_active)
			draw_set_transform(Vector2.ZERO)
		else:
			var sweep := clampf(elapsed_active / 0.2, 0.0, 1.0)
			var w_ang := direction.angle() + lerpf(-half, half, sweep)
			var hand := Vector2(0, -24)
			for i in range(10):
				var f0 := float(i) / 10.0
				var f1 := float(i + 1) / 10.0
				var p0 := hand + Vector2.from_angle(w_ang + sin(f0 * PI * 1.7) * 0.25) * (radius * f0)
				var p1 := hand + Vector2.from_angle(w_ang + sin(f1 * PI * 1.7) * 0.25) * (radius * f1)
				ART.stroke(self,p0,p1,ART.GOLD if i % 2 == 0 else Color("997e83"),2.8)
			draw_circle(hand + Vector2.from_angle(w_ang) * radius, 3.5, Color("ffd399"))
	else:
		var draw_r := radius
		if spec.kind == "ring" and not warning and not bool(spec.get("full_sweep", false)):
			draw_r *= clampf(elapsed_active / 0.45, 0.0, 1.0)
		if warning and spec.kind != "mine" and not (spec.kind == "disk" and spec.has("from_position")):
			return
		if spec.kind in ["haze","pool"]:
			draw_circle(Vector2.ZERO, draw_r, Color(tint, 0.24), true, -1, true)
			for i in 7:
				var offset := Vector2.from_angle(i*2.4)*draw_r*(.22+.09*(i%5))
				var puff := maxf(2,draw_r*(.09+.025*sin(age*4+i)))
				if spec.kind == "pool":
					draw_arc(offset,puff,0.1,2.75,16,Color("c8df8a"),1.7,true)
					draw_circle(offset-Vector2(0,puff*.65),2.1,Color("d4e7ab"))
				else:
					draw_circle(offset+Vector2(0,-sin(age+i)*5),puff,Color("a4889944"),true,-1,true)
		if spec.kind == "mine":
			draw_circle(Vector2.ZERO,10,ART.INK,true,-1,true)
			draw_circle(Vector2.ZERO,8,ART.GOLD,true,-1,true)
			draw_circle(Vector2.ZERO,5,Color("603644"),true,-1,true)
			draw_circle(Vector2.ZERO, 2.6 + sin(age * 12.0) * 0.8, ART.LIGHT, true, -1, true)
			for i in 4:
				draw_circle(Vector2.from_angle(i*PI*.5)*6.3,1.1,ART.INK)
		elif spec.kind == "disk" and warning and delay > 0.0:
			var k := clampf(age / delay, 0.0, 1.0)
			if spec.has("from_position"):
				var start_local: Vector2 = Vector2(spec.from_position) - global_position
				var arc_h := float(spec.get("arc_height", 65.0))
				var flight_pos := start_local.lerp(Vector2.ZERO, k) + Vector2(0, -32.0 * (1.0 - k) - sin(PI * k) * arc_h)
				draw_circle(flight_pos, 6.0, Color("bd803e"))
				draw_arc(flight_pos, 6.0, 0, TAU, 16, Color("312128"), 1.5, true)
				draw_circle(flight_pos, 2.6, Color("ffb44f"))
		elif spec.kind == "ring" and bool(spec.get("whip_style", false)) and not warning:
			var w_ang := direction.angle() + clampf(elapsed_active / 0.35, 0.0, 1.0) * TAU
			var hand := Vector2(0, -24)
			for i in range(10):
				var f0 := float(i) / 10.0
				var f1 := float(i + 1) / 10.0
				var p0 := hand + Vector2.from_angle(w_ang - f0 * 0.5) * (radius * f0)
				var p1 := hand + Vector2.from_angle(w_ang - f1 * 0.5) * (radius * f1)
				ART.stroke(self,p0,p1,ART.GOLD if i % 2 == 0 else Color("997e83"),2.8)
			draw_circle(hand + Vector2.from_angle(w_ang) * radius, 3.5, Color("ffd399"))
		elif spec.kind == "ring" and bool(spec.get("electric", false)):
			var e_col := Color("ff9e36")
			for i in range(10):
				var ang := float(i) * TAU / 10.0 + age * 4.0
				var p_end := Vector2.from_angle(ang) * draw_r
				var mid := p_end * 0.5 + Vector2.from_angle(ang + 1.3) * sin(age * 35.0 + float(i) * 7.0) * 10.0
				draw_line(Vector2(0, -18), mid, e_col, 3.0, true)
				draw_line(mid, p_end, Color("fff0b6"), 1.4, true)
		elif spec.kind in ["disk", "ring"]:
			var progress := clampf(elapsed_active / float(spec.get("duration", 0.5 if spec.kind == "ring" else 0.2)), 0.0, 1.0)
			for i in 16:
				var axis := Vector2.from_angle(i * TAU / 16.0)
				var dust := axis * (draw_r if spec.kind == "ring" else radius * sqrt(progress)) * (0.91 + 0.08 * sin(i * 7.0))
				draw_circle(dust, 2.0 + 5.0 * (1.0 - progress), Color(0.78, 0.62, 0.48, 0.8 * (1.0 - progress)), true, -1, true)
