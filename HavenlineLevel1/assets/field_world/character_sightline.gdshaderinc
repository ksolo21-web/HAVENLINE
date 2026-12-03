// Project the actor capsule into the actual gameplay view. The world-space
// aperture retains its proportions on both displays and at pinch zoom.
global uniform vec3 field_player_feet;
global uniform vec3 field_player_eye;
global uniform vec4 field_survivor_a;
global uniform vec4 field_survivor_b;

float field_sightline_offset_sq(vec3 point, vec3 feet, vec3 eye) {
	vec3 relative = point - (feet + vec3(0.0, 0.16, 0.0));
	float depth = dot(relative, eye);
	if (depth <= 0.0 || depth > 9.0) {
		return 1.0;
	}
	vec3 body = vec3(0.0, 1.58, 0.0);
	vec3 projected_body = body - eye * dot(body, eye);
	vec3 projected = relative - eye * depth;
	float along = clamp(dot(projected, projected_body) / max(dot(projected_body, projected_body), 0.001), 0.0, 1.0);
	if (dot(relative - along * body, eye) <= 0.0) {
		return 1.0;
	}
	vec3 offset = projected - along * projected_body;
	return dot(offset, offset);
}

bool covers_field_actor(vec3 point, vec2 pixel, vec3 pass_direction, bool keep_working_bark) {
	vec3 eye = field_player_eye;
	// Keep intact light-space shadows and other views.
	if (dot(eye, pass_direction) < 0.999) {
		return false;
	}
	float radius_squared = field_sightline_offset_sq(point, field_player_feet, eye);
	if (!keep_working_bark && field_survivor_a.w > 0.5) {
		radius_squared = min(radius_squared, field_sightline_offset_sq(point, field_survivor_a.xyz, eye));
	}
	if (!keep_working_bark && field_survivor_b.w > 0.5) {
		radius_squared = min(radius_squared, field_sightline_offset_sq(point, field_survivor_b.xyz, eye));
	}
	if (radius_squared >= 0.66 * 0.66) {
		return false;
	}
	float rim = smoothstep(0.49 * 0.49, 0.66 * 0.66, radius_squared);
	float dither = fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
	return dither >= rim;
}
