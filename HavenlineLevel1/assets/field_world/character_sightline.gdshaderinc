// Project the actor capsule into the actual gameplay view. The world-space
// aperture retains its proportions on both displays and at pinch zoom.
global uniform vec3 field_player_feet;
global uniform vec3 field_player_eye;
global uniform vec4 field_survivor_a;
global uniform vec4 field_survivor_b;

float field_sightline_offset_sq(vec3 point, vec3 feet, vec3 eye, float rim_sq) {
	vec3 relative = point - (feet + vec3(0.0, 0.16, 0.0));
	// Most foliage fragments are to one side of the projected body. Reject
	// them before calculating the distance to the top or bottom of the rim.
	float horizontal_view_sq = max(1.0 - eye.y * eye.y, 0.001);
	float lateral = relative.x * eye.z - relative.z * eye.x;
	float lateral_sq = lateral * lateral;
	if (lateral_sq >= rim_sq * horizontal_view_sq) {
		return rim_sq;
	}
	float depth = dot(relative, eye);
	if (depth <= 0.0 || depth > 9.0) {
		return rim_sq;
	}
	float projected_y = relative.y - eye.y * depth;
	float along = clamp(projected_y / horizontal_view_sq, 0.0, 1.58);
	if (depth - eye.y * along <= 0.0) {
		return rim_sq;
	}
	float vertical = projected_y - along * horizontal_view_sq;
	return (lateral_sq + vertical * vertical) / horizontal_view_sq;
}

float field_sightline_offset_sq(vec3 point, vec3 feet, vec3 eye) {
	return field_sightline_offset_sq(point, feet, eye, 0.66 * 0.66);
}

bool covers_field_actor(vec3 point, vec2 pixel, vec3 pass_direction) {
	vec3 eye = field_player_eye;
	// Keep intact light-space shadows and other views.
	if (dot(eye, pass_direction) < 0.999) {
		return false;
	}
	float radius_squared = field_sightline_offset_sq(point, field_player_feet, eye);
	if (field_survivor_a.w > 0.5) {
		radius_squared = min(radius_squared, field_sightline_offset_sq(point, field_survivor_a.xyz, eye));
	}
	if (field_survivor_b.w > 0.5) {
		radius_squared = min(radius_squared, field_sightline_offset_sq(point, field_survivor_b.xyz, eye));
	}
	if (radius_squared >= 0.66 * 0.66) {
		return false;
	}
	float rim = smoothstep(0.49 * 0.49, 0.66 * 0.66, radius_squared);
	float dither = fract(52.9829189 * fract(dot(floor(pixel), vec2(0.06711056, 0.00583715))));
	return dither >= rim;
}
