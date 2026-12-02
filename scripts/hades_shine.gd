class_name HadesShine
extends RefCounted

## Shared Hades-style luminous beacon, star glint, and rising sparkle drawer.

static func draw_shine(canvas: CanvasItem, center: Vector2, t: float, base_color: Color, intensity := 1.0, scale_factor := 1.0, tall_beam := true) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 2.8)
	var glint := pow(maxf(0.0, sin(t * 1.9)), 6.0)
	var a := intensity * (0.65 + 0.35 * pulse)
	var glow_r := 26.0 * scale_factor * (0.9 + 0.14 * pulse)

	# Elliptical floor aura
	canvas.draw_set_transform(center, 0.0, Vector2(1.0, 0.48))
	canvas.draw_circle(Vector2.ZERO, glow_r * 1.25, Color(base_color.r, base_color.g, base_color.b, 0.12 * a))
	canvas.draw_circle(Vector2.ZERO, glow_r * 0.78, Color(base_color.r, base_color.g, base_color.b, 0.22 * a))
	canvas.draw_arc(Vector2.ZERO, glow_r, 0.0, TAU, 32, Color(base_color.r, base_color.g, base_color.b, 0.65 * a), 2.2 * scale_factor, true)
	canvas.draw_set_transform(Vector2.ZERO)

	# Soft vertical light column
	if tall_beam:
		var beam_h := (62.0 + 14.0 * pulse) * scale_factor
		var half_w := 14.0 * scale_factor
		var beam_pts := PackedVector2Array([
			center + Vector2(-half_w, 0.0),
			center + Vector2(half_w, 0.0),
			center + Vector2(half_w * 0.45, -beam_h),
			center + Vector2(-half_w * 0.45, -beam_h)
		])
		var beam_cols := PackedColorArray([
			Color(base_color.r, base_color.g, base_color.b, 0.22 * a),
			Color(base_color.r, base_color.g, base_color.b, 0.22 * a),
			Color(base_color.r, base_color.g, base_color.b, 0.0),
			Color(base_color.r, base_color.g, base_color.b, 0.0)
		])
		canvas.draw_polygon(beam_pts, beam_cols)

	# 4-point star glint flare
	var star_pos := center + Vector2(0.0, -20.0 * scale_factor)
	var arm_len := (11.0 + 10.0 * glint + 3.0 * pulse) * scale_factor
	var rot := t * 0.45
	for axis in 2:
		var dir := Vector2.from_angle(rot + float(axis) * PI * 0.5)
		canvas.draw_line(star_pos - dir * arm_len, star_pos + dir * arm_len, Color(1.0, 0.96, 0.82, (0.5 + 0.5 * glint) * a), 2.0 * scale_factor, true)
	var diag := arm_len * 0.48
	for axis in 2:
		var dir := Vector2.from_angle(rot + PI * 0.25 + float(axis) * PI * 0.5)
		canvas.draw_line(star_pos - dir * diag, star_pos + dir * diag, Color(base_color.r, base_color.g, base_color.b, 0.75 * a), 1.4 * scale_factor, true)
	canvas.draw_circle(star_pos, (3.2 + 2.0 * glint) * scale_factor, Color(1.0, 0.98, 0.88, 0.9 * a))

	# Rising floating sparkle motes
	for i in 6:
		var seed_f := float(i) * 1.618
		var cycle := fposmod(t * 0.55 + seed_f, 1.0)
		var mx := sin(seed_f * 9.0 + cycle * 4.5) * 18.0 * scale_factor
		var my := lerpf(-4.0, -56.0 * scale_factor, cycle)
		var mote_a := sin(cycle * PI) * 0.9 * a
		var mote_r := (1.6 + 1.2 * (1.0 - cycle)) * scale_factor
		var mote_col := Color(1.0, 0.96, 0.78, mote_a) if (i % 2 == 0) else Color(base_color.r, base_color.g, base_color.b, mote_a)
		canvas.draw_circle(center + Vector2(mx, my), mote_r, mote_col)
