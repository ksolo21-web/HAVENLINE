shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// Banded banknote bundle, procedural PBR in the model's own space. The
// imported paint is a smeared projection that reads as a flat bright-green
// block; this keeps the authored mesh and gives it paper, print and band.
uniform vec3 bounds_min = vec3(-0.1748, 0.0, -0.0834);
uniform vec3 bounds_max = vec3(0.1752, 0.1694, 0.0859);
uniform vec4 note_paper : source_color = vec4(0.58, 0.64, 0.52, 1.0);
uniform vec4 note_ink : source_color = vec4(0.22, 0.31, 0.24, 1.0);
uniform vec4 edge_paper : source_color = vec4(0.83, 0.84, 0.76, 1.0);
uniform vec4 band_paper : source_color = vec4(0.70, 0.55, 0.36, 1.0);
varying vec3 local_point;
varying vec3 local_normal;
void vertex(){local_point=VERTEX;local_normal=NORMAL;}
void fragment(){
	vec3 size=max(bounds_max-bounds_min,vec3(.001));
	vec3 q=(local_point-bounds_min)/size;
	vec3 n=abs(normalize(local_normal));
	float top=smoothstep(.55,.8,n.y);
	// Printed face: muted note paper, guilloche rosette and fine engraving.
	vec2 c=(q.xz-vec2(.5))*vec2(size.x/size.z,1.);
	float r=length(c-vec2(.62,0.));
	float rosette=smoothstep(.04,.0,abs(sin(r*58.+atan(c.y,c.x-.62)*6.)*.5+.5-.5)-.02)*(1.-smoothstep(.20,.26,r));
	float engraving=.5+.5*sin(q.z*190.+sin(q.x*40.)*2.);
	float frame=1.-smoothstep(.0,.035,min(min(q.x,1.-q.x),min(q.z,1.-q.z)));
	vec3 face=mix(note_paper.rgb,note_ink.rgb,clamp(rosette*.55+frame*.45+engraving*.10,0.,1.));
	// Stack edges on the sides: many thin sheets, slightly uneven.
	float sheets=.5+.5*sin(q.y*size.y*2600.);
	float wobble=.5+.5*sin(q.x*31.+q.z*23.+q.y*90.);
	vec3 edge=mix(edge_paper.rgb*.86,edge_paper.rgb,sheets)*mix(.92,1.,wobble);
	edge=mix(edge,note_paper.rgb,.25);
	vec3 albedo=mix(edge,face,top);
	// Kraft band around the middle of the bundle.
	float band=1.-smoothstep(.075,.085,abs(q.x-.5));
	float fibre=.5+.5*sin(q.y*300.+q.z*170.);
	albedo=mix(albedo,band_paper.rgb*(.92+.08*fibre),band);
	ALBEDO=albedo;
	ROUGHNESS=mix(mix(.78,.62,top),.84,band);
	SPECULAR=.34;
	METALLIC=0.;
	float ridge=(1.-top)*(sheets-.5)*.35;
	NORMAL_MAP=normalize(vec3(0.,ridge,1.))*.5+.5;
	NORMAL_MAP_DEPTH=.6;
}
