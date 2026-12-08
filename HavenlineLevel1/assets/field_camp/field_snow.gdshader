shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform float reveal : hint_range(0.,1.) = 0.;
uniform bool packed_floor = false;
varying vec2 field_xz;
float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.103,.0973));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}
float snow_noise(vec2 p) {
	vec2 i=floor(p), t=fract(p); t=t*t*(3.-2.*t);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),t.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.)),t.x),t.y);
}
void vertex() { field_xz=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
void fragment(){
	vec2 p=field_xz;
	float broad=snow_noise(p*.42)-.5;
	float fine=snow_noise(p*7.8)-.5;
	vec3 color=vec3(1.002,1.060,1.092)+broad*vec3(.032,.023,.012)+fine*.01;
	float court=0.;
	// Before payment every sample is ordinary snow, including the center.
	if (packed_floor && reveal > 0.) {
		float distance_fade=min(length(p)*.12,.79);
		court=smoothstep(distance_fade,distance_fade+.18,reveal);
		vec3 packed=vec3(.95,.705,.57)+broad*vec3(.047,.038,.021)+fine*.016;
		float amber=(1.-smoothstep(.04,.19,abs(reveal-distance_fade-.08)))*smoothstep(0.,.12,reveal)*(1.-smoothstep(.80,1.,reveal));
		color=mix(color,packed,court);
		color=mix(color,vec3(.98,.69,.34),amber*court*.67);
	}
	ALBEDO=OUTPUT_IS_SRGB?color:pow(color,vec3(2.2));
	EMISSION=mix(vec3(.052,.054,.058),vec3(.040,.026,.020),court);
	ROUGHNESS=.94;
	SPECULAR=.15;
}
