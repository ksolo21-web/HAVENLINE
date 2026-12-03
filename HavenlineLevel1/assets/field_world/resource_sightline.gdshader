shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_prepass_alpha, cull_disabled;
#include "res://assets/field_world/character_sightline.gdshaderinc"

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D paint_ultra : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D relief_ultra : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 emission : source_color;
uniform float emission_energy;
uniform sampler2D emission_map : source_color, filter_linear, repeat_enable;
uniform bool has_emission_map;
uniform bool multiply_emission;
uniform float roughness = 1.0;
uniform float metalness;
uniform float specular = 0.5;
uniform float relief_depth = 1.0;
uniform bool has_relief;
uniform bool vertex_paint;
uniform bool ultra_filter;
uniform bool canopy;
uniform bool pine_bark;
uniform bool keep_working_trunk;
uniform bool show_back_faces;
uniform bool worker_in_view;
uniform vec3 worker_origin;
varying vec3 world_position;
varying vec3 source_origin;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	source_origin = MODEL_MATRIX[3].xyz;
}

// Fade the foreground pine as one silhouette. Carving a hole through
// overlapping skirts left an opaque crescent across the character's boots.
float pine_occlusion(vec3 feet, vec3 eye) {
	vec3 crown_center = source_origin + vec3(0.0, 0.92, 0.0);
	vec3 offset = crown_center - feet - vec3(0.0, 0.78, 0.0);
	float depth = dot(offset, eye);
	vec3 projected = offset - eye * depth;
	// The near-facing skirt can still cover the player when the crown
	// center is alongside them. Uncover that shared depth gradually.
	float foreground = smoothstep(-0.32, 0.07, depth) * (1.0 - smoothstep(4.15, 4.4, depth));
	float center_weight = 1.0 - smoothstep(0.57, 1.30, length(projected));
	return foreground * center_weight;
}

void fragment() {
	if (!FRONT_FACING && !show_back_faces) {
		discard;
	}
	vec3 eye = INV_VIEW_MATRIX[2].xyz;
	bool main_view = dot(eye, field_player_eye) > 0.999;
	float opacity = 1.0;
	if (main_view) {
		if (canopy || pine_bark) {
			float obstruction = pine_occlusion(field_player_feet, eye);
			if (worker_in_view) {
				obstruction = max(obstruction, pine_occlusion(worker_origin, eye));
			}
			float fade = smoothstep(0.05, 0.70, obstruction);
			opacity = mix(1.0, 0.022, fade);
			if (pine_bark && keep_working_trunk) {
				opacity = max(opacity, 0.82);
			}
			float body_distance = sqrt(field_player_sightline_offset_sq(world_position, eye));
			opacity *= mix(1.0, smoothstep(0.23, 0.65, body_distance), fade);
		} else if (covers_field_player(world_position, FRAGCOORD.xy, eye)) {
			discard;
		}
	}
	// The prepass retains ordinary depth and shadows where the crown is intact.
	// The obstructing canopy blends as a whole in the gameplay camera.
	ALPHA = opacity;
	if (opacity < 0.004) {
		discard;
	}
	vec3 albedo = ultra_filter ? texture(paint_ultra, UV).rgb : texture(paint, UV).rgb;
	ALBEDO = albedo * tint.rgb * (vertex_paint ? COLOR.rgb : vec3(1.0));
	ROUGHNESS = roughness;
	METALLIC = metalness;
	SPECULAR = specular;
	vec3 fill = emission.rgb;
	if (has_emission_map) {
		vec3 mapped = texture(emission_map, UV).rgb;
		fill = multiply_emission ? fill * mapped : fill + mapped;
	}
	EMISSION = fill * emission_energy;
	if (has_relief) {
		NORMAL_MAP = ultra_filter ? texture(relief_ultra, UV).rgb : texture(relief, UV).rgb;
		NORMAL_MAP_DEPTH = relief_depth;
	}
}
