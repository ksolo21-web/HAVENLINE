shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, depth_draw_opaque;

void vertex() {
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	// Nudge reverse-Z depth behind the source to tolerate small rounding
	// differences between the compressed lit mesh and the position-only pass.
	POSITION.z -= 0.00003 * POSITION.w;
}

void fragment() {
	ALBEDO = vec3(0.0);
}
