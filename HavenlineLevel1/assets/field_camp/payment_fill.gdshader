shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// Payment pad deck: a grounded, lit timber deck under a snow dusting. The
// funded share reads as freshly swept, pine-stained boards; the unpaid share
// is weathered grey timber with packed snow in the seams. No flat fills.
uniform float paid : hint_range(0.,1.) = 0.;
uniform vec4 grounded : source_color = vec4(.20,.23,.18,1.);
uniform vec4 funded : source_color = vec4(.24,.77,.12,1.);
varying float z_on_plot;
varying vec3 plot_point;
void vertex(){z_on_plot=VERTEX.z;plot_point=VERTEX;}
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){
	vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void fragment(){
	float t=clamp((z_on_plot+1.06)/2.12,0.,1.);
	// Boards run across the plot, 0.24 m wide, with staggered butt joints.
	float board_v=plot_point.z/.24;
	float row=floor(board_v);
	float across=fract(board_v);
	float joint_u=plot_point.x/1.30+hash(vec2(row,3.1));
	float seam=1.-smoothstep(.0,.06,min(across,1.-across));
	float butt=1.-smoothstep(.0,.012,min(fract(joint_u),1.-fract(joint_u))*1.30);
	float groove=max(seam,butt);
	float board=hash(vec2(row,floor(joint_u)));
	float grain=noise(vec2(plot_point.x*2.2,board_v*9.+board*7.))*.6+noise(vec2(plot_point.x*9.,board_v*31.))*.4;
	// The edge of the funded share is a soft, swept line rather than a cut.
	float sweep=(noise(plot_point.xz*6.)-.5)*.035;
	float stained=1.-smoothstep(paid-.03,paid+.03,t+sweep);
	float luma=dot(funded.rgb,vec3(.299,.587,.114));
	vec3 pine_stain=mix(vec3(luma),funded.rgb,.42)*vec3(.62,.70,.52);
	vec3 weathered=mix(vec3(.37,.35,.33),grounded.rgb,.35);
	vec3 timber=mix(weathered,pine_stain,stained);
	timber*=.82+.30*grain+.10*(board-.5);
	// Packed snow sits in the seams and drifts over the unpaid boards.
	float drift=smoothstep(.52,.86,noise(plot_point.xz*2.7+vec2(4.,9.)));
	float snow=clamp(groove*.85+drift*(1.-stained)*.55+drift*stained*.12,0.,1.);
	vec3 albedo=mix(timber,vec3(.86,.90,.93),snow);
	albedo*=1.-groove*(1.-snow)*.45;
	ALBEDO=albedo;
	ROUGHNESS=mix(mix(.78,.70,stained),.93,snow);
	SPECULAR=.32;
	METALLIC=0.;
	// The deck mesh carries no normals or tangents: light it as a level
	// surface and tilt that normal with the grain and board grooves.
	float gx=(noise(vec2(plot_point.x*9.+.05,board_v*31.))-noise(vec2(plot_point.x*9.-.05,board_v*31.)))*.35;
	float gz=seam*(across<.5?1.:-1.)*.45;
	vec3 deck_normal=normalize(vec3(gx,1.,gz));
	NORMAL=normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(deck_normal,0.)).xyz);
}
