"""Linux visual regression aid. Requires swiftc on PATH, EGL (Mesa is fine),
and Python packages moderngl, Pillow, numpy. Run from repository root:

    python3 Tools/Preview/preview.py /tmp/liquid-optics.png

Reuses the actual Swift solver and translates the two fragment bodies for
OpenGL. This is neither Metal validation nor a screenshot of iOS.
"""
from pathlib import Path
import subprocess
import sys
import tempfile

import moderngl as gl
import numpy as np
from PIL import Image


def particles(aspect):
    with tempfile.TemporaryDirectory() as work:
        binary = Path(work) / "simulate"
        sources = sorted(Path("Core").glob("*.swift"))
        subprocess.run(["swiftc", *sources, "Tools/Preview/main.swift", "-o", binary],
                       check=True)
        return np.loadtxt(subprocess.check_output([binary, str(aspect)]).splitlines(), dtype="f4")


def glsl(body):
    for size in "234":
        for name in ["float", "half"]:
            body = body.replace(name + size, "vec" + size)
    return (body.replace("0.0h", "0.0").replace("1.0h", "1.0")
            .replace("in.uv", "local")
            .replace("field.sample(linearClamp, ", "texture(field, ")
            .replace("uint i=0", "int i=0")
            .replace("saturate(-dot(I,N))", "clamp(-dot(I,N),0.,1.)")
            .replace("return vec4(vec3(develop(bg)),1.0);",
                     "{result=vec4(develop(bg),1.0);return;}")
            .replace("return vec4", "result=vec4"))


def draw(width=720, height=1560):
    points = particles(height/width)
    ctx = gl.create_context(standalone=True, backend="egl")
    source = Path("App/Optics.metal").read_text()
    density = ctx.program(vertex_shader="""#version 330
        uniform float aspect;
        in vec3 point;
        out vec2 local;
        void main() {
            local=(vec2(gl_VertexID&1, gl_VertexID>>1)*2.-1.)*4.;
            gl_Position=vec4((point.xy+local*point.z)/vec2(1,aspect)*2.-1.,0.,1.);
        }""", fragment_shader="""#version 330
        in vec2 local;
        out vec4 result;
        vec3 saturate(vec3 x) {return clamp(x,0.,1.);}
        void main(){
        """ + glsl(source[source.index("float r2"):source.index("vertex Raster canvas")]))
    density["aspect"].value = height/width
    fw = min(480, max(128, width//2))
    field = ctx.texture((fw, round(fw*height/width)), 4, dtype="f2")
    field.repeat_x = field.repeat_y = False
    deposit = ctx.framebuffer([field])
    deposit.use()
    deposit.clear()
    ctx.enable(gl.BLEND)
    ctx.blend_func = gl.ONE, gl.ONE
    instances = ctx.vertex_array(density, [(ctx.buffer(points.tobytes()), "3f /i", "point")])
    instances.render(mode=gl.TRIANGLE_STRIP, vertices=4, instances=len(points))
    ctx.disable(gl.BLEND)

    optics = ctx.program(vertex_shader="""#version 330
        out vec2 uv;
        void main(){
            uv=vec2(gl_VertexID&2,(gl_VertexID<<1)&2);
            gl_Position=vec4(uv*2.-1.,0.,1.);
        }""", fragment_shader="#version 330\n" + glsl(
        source[source.index("float gaussian"):source.index("fragment half4 optics")] + """
        uniform vec4 frame,w,waves[6];
        uniform sampler2D field;
        in vec2 uv;
        out vec4 result;
        void main(){
        """ + source[source.index("float aspect = frame.x"):]))
    triangle = ctx.vertex_array(optics, [])
    screen = ctx.simple_framebuffer((width, height), dtype="f2")
    screen.use()
    field.use()
    optics["waves"].write(np.zeros((6, 4), np.float32).tobytes())
    out = Image.new("RGB", (width*4, height*2))
    for i in range(8):
        optics["frame"].value = (height/width, 23/60, 1, i//4)
        optics["w"].value = np.eye(4)[i % 4]
        triangle.render(vertices=3)
        rgb = np.frombuffer(screen.read(dtype="f2"), np.float16).reshape(
            height, width, 3).astype("f4")
        assert np.isfinite(rgb).all() and rgb.std() > 0.01
        srgb = np.where(rgb < 0.0031308, rgb*12.92, 1.055*rgb**(1/2.4)-0.055)
        out.paste(Image.fromarray(np.uint8(255*srgb)), ((i%4)*width, (i//4)*height))
    return out


if __name__ == "__main__":
    draw(*map(int, sys.argv[2:])).save(sys.argv[1])
