"""Surfaceless llvmpipe component probe: submitted primitives vs visible samples."""
import ctypes as C, os, json
os.environ.setdefault("EGL_PLATFORM","surfaceless")
os.environ.setdefault("LIBGL_ALWAYS_SOFTWARE","1")
egl=C.CDLL("libEGL.so.1"); gl=C.CDLL("libGL.so.1")
I,U,P,B,F=C.c_int,C.c_uint,C.c_void_p,C.c_char_p,C.c_float
def fn(lib,name,ret,*args):
    a=getattr(lib,name); a.restype=ret; a.argtypes=args; return a
def attrib(*v): return (I*len(v))(*v)
assert fn(egl,"eglBindAPI",U,U)(0x30A2)
d=fn(egl,"eglGetDisplay",P,P)(None); assert d
major,minor=I(),I()
assert fn(egl,"eglInitialize",U,P,P,P)(d,C.byref(major),C.byref(minor))
cfg,n=P(),I()
assert fn(egl,"eglChooseConfig",U,P,P,P,I,P)(d,attrib(0x3033,1,0x3040,8,0x3038),C.byref(cfg),1,C.byref(n)) and n.value
s=fn(egl,"eglCreatePbufferSurface",P,P,P,P)(d,cfg,attrib(0x3057,64,0x3056,64,0x3038))
ctx=fn(egl,"eglCreateContext",P,P,P,P,P)(d,cfg,None,attrib(0x3098,4,0x30FB,5,0x30FD,1,0x3038))
assert s and ctx and fn(egl,"eglMakeCurrent",U,P,P,P,P)(d,s,s,ctx)
print(fn(gl,"glGetString",B,U)(0x1F01).decode())
def compile_shader(kind,src):
    sh=fn(gl,"glCreateShader",U,U)(kind)
    code=B(src.encode()); fn(gl,"glShaderSource",None,U,I,P,P)(sh,1,C.byref(code),None)
    fn(gl,"glCompileShader",None,U)(sh); ok=I()
    fn(gl,"glGetShaderiv",None,U,U,P)(sh,0x8B81,C.byref(ok))
    assert ok.value, src
    return sh
vs=compile_shader(0x8B31,"""#version 450 core
uniform int mode;
void main() {
    vec2 triangle[3] = vec2[3](vec2(-.15,-.15),vec2(.15,-.15),vec2(0,.15));
    vec2 p = triangle[gl_VertexID];
    if (mode == 2 && gl_InstanceID == 1) p = p * .001 + vec2(0,-12);
    else p.x += mode == 1 || gl_InstanceID == 1 ? .40 : -.40;
    gl_Position = vec4(p,0,1);
}""")
fs=compile_shader(0x8B30,"#version 450 core\nout vec4 color;void main(){color=vec4(1);}")
program=fn(gl,"glCreateProgram",U)()
for sh in (vs,fs):fn(gl,"glAttachShader",None,U,U)(program,sh)
fn(gl,"glLinkProgram",None,U)(program);ok=I();fn(gl,"glGetProgramiv",None,U,U,P)(program,0x8B82,C.byref(ok));assert ok.value
fn(gl,"glUseProgram",None,U)(program)
mode=fn(gl,"glGetUniformLocation",I,U,B)(program,b"mode"); assert mode>=0
vao=U();fn(gl,"glGenVertexArrays",None,I,P)(1,C.byref(vao));fn(gl,"glBindVertexArray",None,U)(vao)
fn(gl,"glViewport",None,I,I,I,I)(0,0,64,64)
def measure(proxy_count,hide,live):
    out=[]
    for target in (0x82ef,0x8914):
        q=U();v=U()
        fn(gl,"glGenQueries",None,I,P)(1,C.byref(q));fn(gl,"glBeginQuery",None,U,U)(target,q)
        fn(gl,"glUniform1i",None,I,I)(mode,2 if hide else 0)
        fn(gl,"glDrawArraysInstanced",None,U,I,I,I)(4,0,3,proxy_count)
        if live:
            fn(gl,"glUniform1i",None,I,I)(mode,1)
            fn(gl,"glDrawArrays",None,U,I,I)(4,0,3)
        fn(gl,"glEndQuery",None,U)(target)
        fn(gl,"glGetQueryObjectuiv",None,U,U,P)(q,0x8866,C.byref(v))
        out.append(v.value)
    return out
poses={"two_proxies":measure(2,False,False),"shrunk_proxy_only":measure(2,True,False),"shrunk_proxy_plus_live":measure(2,True,True),"removed_proxy_plus_live":measure(1,False,True)}
assert [v[0] for v in poses.values()]==[2,2,3,2],poses
assert poses["two_proxies"][1]==poses["shrunk_proxy_plus_live"][1]==poses["removed_proxy_plus_live"][1]>poses["shrunk_proxy_only"][1]>0,poses
print(json.dumps(poses))
