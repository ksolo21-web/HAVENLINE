// Project the actor capsule into the actual gameplay view. The world-space
// aperture retains its proportions on both displays and at pinch zoom.
global uniform vec3 field_player_feet;
global uniform vec3 field_player_eye;
global uniform vec4 field_survivor_a;
global uniform vec4 field_survivor_b;

// The actor aperture: fully open inside FIELD_SIGHTLINE_CLEAR, then a wide,
// eased fade to FIELD_SIGHTLINE_RIM. The outer rim stays at 0.66 m, matching
// CHARACTER_RIM in field_resource_sightline.gd, so CPU culling is unchanged.
const float FIELD_SIGHTLINE_RIM = 0.66;
const float FIELD_SIGHTLINE_CLEAR = 0.38;

// Eased coverage (0 = open, 1 = solid) from a squared offset, in linear metres.
float field_sightline_feather(float clear_radius, float rim, float offset_sq) {
	float t = clamp((sqrt(offset_sq) - clear_radius) / max(rim - clear_radius, 0.001), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

// Interleaved gradient noise with a 2x2 rotation: no visible ordered grid at
// device resolution, so a partly open canopy reads as a translucent fade.
float field_sightline_dither(vec2 pixel) {
	vec2 p = floor(pixel);
	float ign = fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
	float cell = mod(p.x + 2.0 * p.y, 4.0) * 0.25;
	return fract(ign + cell * 0.381966);
}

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
	float rim = field_sightline_feather(FIELD_SIGHTLINE_CLEAR, FIELD_SIGHTLINE_RIM, radius_squared);
	return field_sightline_dither(pixel) >= rim;
}
