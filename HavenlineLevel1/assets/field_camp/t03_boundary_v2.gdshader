shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://assets/field_world/character_sightline.gdshaderinc"
uniform vec4 base_color : source_color=vec4(1.0);
uniform float roughness_value=0.85;
uniform float metallic_value=0.0;
uniform vec3 emission_color=vec3(0.0);
uniform float detail_strength=0.05;
uniform float ground_bounce=0.0;
uniform float detail_scale=3.0;
uniform bool use_reference_grain=false;
uniform bool vertex_palette=false;
uniform vec4 dark_timber_tint : source_color=vec4(1.0);
uniform vec4 snow_tint : source_color=vec4(1.0);
uniform vec4 rope_tint : source_color=vec4(1.0);
uniform sampler2D reference_grain : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 world_position;
float h(vec3 q){q=fract(q*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
void vertex(){world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
    if(covers_field_actor(world_position, FRAGCOORD.xy, INV_VIEW_MATRIX[2].xyz)){ discard; }
    float g=(h(floor(world_position*detail_scale))-.5)*2.;
    vec3 paint=base_color.rgb;
    vec3 emission=emission_color;
    float bounce=ground_bounce;
    bool grain_enabled=use_reference_grain;
    if(vertex_palette){
        int surface=int(round(UV2.x));
        grain_enabled=surface==0;
        if(surface==1){ paint=dark_timber_tint.rgb; }
        if(surface==2){ paint=snow_tint.rgb; emission=vec3(.16,.188,.218); bounce=0.; }
        if(surface==3){ paint=rope_tint.rgb; emission=vec3(.118,.08,.046); bounce=0.; }
    }
    vec3 albedo=paint*COLOR.rgb;
    if(grain_enabled){
        vec2 grain_uv=vec2(fract(UV.x),1.0-abs(mod(UV.y,2.0)-1.0));
        albedo*=texture(reference_grain,grain_uv).rgb;
    }
    ALBEDO=clamp(albedo*(1.+g*detail_strength),vec3(0.),vec3(1.));
    ROUGHNESS=roughness_value;
    METALLIC=metallic_value;
    EMISSION=emission+bounce*(albedo*vec3(.85,.59,.41)+vec3(.11,.055,.025));
}
