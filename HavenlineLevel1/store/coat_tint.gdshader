shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// UV is UV0, the same layout as Character1Fresh Image_0.
// Nearest sampling and no mipmaps, so a 0/255 mask does not bleed.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : filter_linear_mipmap;
uniform sampler2D orm_tex : filter_linear_mipmap;
uniform sampler2D coat_mask : filter_nearest, repeat_disable;
uniform vec3 coat_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float coat_strength : hint_range(0.0, 1.0) = 0.85;

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	float coat = step(0.5, texture(coat_mask, UV).r);
	vec3 tinted = mix(base, base * coat_tint, coat_strength);
	ALBEDO = mix(base, tinted, coat);
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	AO = orm.r;
	ROUGHNESS = orm.g;
	METALLIC = orm.b;
}
