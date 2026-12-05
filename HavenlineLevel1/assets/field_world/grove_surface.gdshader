shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_fill : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 emission_color : source_color;
uniform float emission_energy;
uniform bool fill_mapped;
uniform bool vertex_paint;
uniform float roughness;
uniform float metallic;
uniform float specular;
uniform vec3 sampled_normal;
uniform float normal_depth;

void fragment() {
	vec3 painted = texture(paint, UV).rgb;
	if (vertex_paint) painted *= COLOR.rgb;
	ALBEDO = tint.rgb * painted;
	METALLIC = metallic;
	SPECULAR = specular;
	ROUGHNESS = roughness;
	NORMAL_MAP = sampled_normal;
	NORMAL_MAP_DEPTH = normal_depth;
	vec3 fill = emission_color.rgb;
	if (fill_mapped) fill *= texture(snow_fill, UV).rgb;
	EMISSION = fill * emission_energy;
}
