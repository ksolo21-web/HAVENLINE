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
uniform vec4 iron_tint : source_color=vec4(0.20,0.21,0.24,1.0);
// Loom 2026-12-12: weathered bark relief and how strongly the golden reference grain tints timber.
uniform float bark_strength=0.0;
uniform float grain_mix=1.0;
// Loom 2026-12-12: textured PBR panel (Meshy palisade) instead of the vertex palette.
uniform bool use_maps=false;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_map : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_disable;
uniform sampler2D emission_map : source_color, hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float fill_strength=1.0;
uniform sampler2D reference_grain : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 world_position;
float h(vec3 q){q=fract(q*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float vn(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.-2.*f);
    float a=h(vec3(i,1.)),b=h(vec3(i+vec2(1.,0.),1.)),c=h(vec3(i+vec2(0.,1.),1.)),d=h(vec3(i+vec2(1.,1.),1.));
    return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);}
void vertex(){world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
    if(covers_field_actor(world_position, FRAGCOORD.xy, INV_VIEW_MATRIX[2].xyz)){ discard; }
    float g=(h(floor(world_position*detail_scale))-.5)*2.;
    vec3 paint=base_color.rgb;
    vec3 emission=emission_color;
    float bounce=ground_bounce;
    bool grain_enabled=use_reference_grain;
    float rough=roughness_value;
    float metal=metallic_value;
    if(use_maps){
        vec3 orm=texture(orm_map,UV).rgb;
        ALBEDO=texture(albedo_map,UV).rgb;
        ROUGHNESS=orm.g;
        METALLIC=orm.b*.6;
        NORMAL_MAP=texture(normal_map,UV).rgb;
        EMISSION=texture(emission_map,UV).rgb*fill_strength;
    } else {
    if(vertex_palette){
        int surface=int(round(UV2.x));
        grain_enabled=surface==0;
        if(surface==1){ paint=dark_timber_tint.rgb; }
        if(surface==2){ paint=snow_tint.rgb; emission=vec3(.16,.188,.218); bounce=0.; }
        if(surface==2){ rough=.62; }
        if(surface==3){ paint=rope_tint.rgb; emission=vec3(.118,.08,.046); bounce=0.; rough=.95; }
        if(surface==4){ paint=iron_tint.rgb; emission=vec3(.030,.032,.036); bounce=0.; rough=.48; metal=.40; }
    }
    vec3 albedo=paint*COLOR.rgb;
    if(grain_enabled){
        vec2 grain_uv=vec2(fract(UV.x),1.0-abs(mod(UV.y,2.0)-1.0));
        albedo*=mix(vec3(1.0),texture(reference_grain,grain_uv).rgb,grain_mix);
        if(bark_strength>0.0){
            // Long vertical bark plates split by darker fissures, plus fine fibre.
            vec2 b=vec2(UV.x*14.,UV.y*1.6);
            float plates=vn(b)*.65+vn(b*vec2(2.3,3.1))*.35;
            float fissure=smoothstep(.30,.48,plates);
            float fibre=vn(vec2(UV.x*60.,UV.y*9.));
            albedo*=mix(1.0,mix(.58,1.06,fissure)*(.92+.16*fibre),bark_strength);
            rough=mix(rough,mix(.97,.78,fissure),bark_strength);
        }
    }
    ALBEDO=clamp(albedo*(1.+g*detail_strength),vec3(0.),vec3(1.));
    ROUGHNESS=rough;
    METALLIC=metal;
    EMISSION=emission+bounce*(albedo*vec3(.85,.59,.41)+vec3(.11,.055,.025));
    }
}
