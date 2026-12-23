#include <metal_stdlib>
using namespace metal;

struct Raster {
    float4 position [[position]];
    float2 uv;
};

// Deposit concentric compact kernels. The first preserves the silhouette,
// the second estimates deep volume, the third measures local curvature.
vertex Raster particleVertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                             device const float4 *points [[buffer(0)]],
                             constant float4 &frame [[buffer(1)]]) {
    float4 particle = points[iid];
    float2 local = (float2(vid & 1, vid >> 1) * 2.0 - 1.0) * 4.0;
    float2 uv = (particle.xy + local * particle.z) / float2(1.0, frame.x);
    return {float4(uv * float2(2,-2) + float2(-1,1), 0, 1), local};
}

fragment half4 densityFragment(Raster in [[stage_in]]) {
    float r2 = dot(in.uv, in.uv);
    float3 k = saturate(1.0 - r2 * float3(1, 0.0625, 0.25));
    float3 density = k*k*k * float3(1,0.0625,0.25);
    float scale = dot(k*k, float3(0.15,0.0059,0.022));
    float2 slope = in.uv * scale;
    return half4(half2(density.x,0.68*density.y + 0.32*density.z),half2(slope));
}

vertex Raster canvasVertex(uint id [[vertex_id]]) {
    float2 uv = float2(id & 2, (id << 1) & 2);
    return {float4(uv * float2(2,-2) + float2(-1,1), 0, 1), uv};
}

constexpr sampler linearClamp(coord::normalized, address::clamp_to_edge, filter::linear);

// All radiance values are linear. The display texture applies the sRGB transfer.

float gaussian(float a) { return exp2(-a*a); }
float strip(float a, float width, float blur) {
    return 1.0 - smoothstep(width - blur, width + blur, abs(a));
}

float3 cyclorama(float2 p, float light, float day) {
    float2 q = p - float2(-0.34, -0.42);
    float pool = exp2(-2.1*dot(q,q));
    float band = dot(p, float2(0.89,0.46));
    float3 paper = mix(float3(0.0025,0.003,0.005) + float3(0.018,0.028,0.044)*pool,
                       float3(0.64,0.67,0.705) + 0.27*pool, day);
    float3 silk = float3(0.64,0.8,1) * gaussian((band + 0.32)*4.8)
                + float3(1,0.76,0.61) * gaussian((band - 0.39)*5.3);
    return paper + silk * light * mix(0.010,0.073,day);
}

// A procedural photographic studio on the reflection sphere. Long light cards,
// black flags and a warm rim remain fixed in world space as the surface turns.
float3 studio(float3 d, float t, float day) {
    float2 s = float2(d.x*0.926 - d.y*0.377, d.x*0.377 + d.y*0.926);
    float x = s.x + 0.11*s.y*s.y, y = s.y + 0.24*s.x*s.x + 0.09*sin(t*0.21);
    float sky = smoothstep(-0.18, 0.96, -y);
    float3 env = mix(float3(0.006,0.008,0.015), float3(0.65,0.79,1.0), sky*sky);
    env += float3(0.42,0.48,0.55) * smoothstep(0.46,1.0,y);
    env += float3(0.19,0.215,0.25)*day;
    env *= 1.0 - 0.95*strip(y+0.08, 0.145,0.045);
    float key = strip(y+0.58,0.096,0.048)*strip(x+0.21,0.52,0.31);
    float slit = strip(y+0.38,0.009,0.009)*strip(x+0.19,0.57,0.045);
    float edge = strip(x-0.77,0.028,0.012)*strip(y,0.47,0.31);
    float glint = gaussian((x+0.58)*18.0)*gaussian((y+0.54)*26.0);
    env += float3(0.87,0.94,1.0)*(key*4.8 + slit*6.0 + glint*34.0);
    env += float3(1,0.79,0.62)*(edge*4.0 + gaussian((y-0.74)*34.0)*2.7);
    env += float3(0.35,0.66,1.0)*strip(x+0.93,0.026,0.016)*3.6;
    return env;
}

float3 develop(float3 x) {
    float3 shoulder = max(x - 0.65, float3(0.0));
    return min(x,float3(0.65)) + 0.35*shoulder/(shoulder+0.35);
}

fragment half4 opticsFragment(Raster in [[stage_in]],
                              texture2d<half> field [[texture(0)]],
                              constant float4 &frame [[buffer(0)]],
                              constant float4 &w [[buffer(1)]],
                              texture2d<half> photo [[texture(1)]],
                              constant float &cameraAspect [[buffer(3)]],
                              constant float4 *waves [[buffer(2)]]) {
    float2 uv = in.uv;
    float aspect = frame.x, t = frame.y, light = frame.z, day = frame.w;
    float2 size = float2(1,aspect);
    float2 p = (uv - 0.5)*size;
    float4 d = float4(field.sample(linearClamp, uv));
    float3 bg = cyclorama(p,light,day);
    float halo = d.y*exp2(-1.8*d.x);
    float3 glow = float3(0.065,0.71,1.0);
    bg *= 1.0 - 0.67*smoothstep(0.0,2.65,d.y);
    bg += light*(halo*float3(0.012,0.019,0.026) + w.w*glow*(0.28*halo + 0.05*d.y));
    float coverage = smoothstep(0.68,0.88,d.x);
    if (coverage <= 0.0) return half4(half3(develop(bg)),1.0h);

    // Accumulating analytic derivatives with the particle pass avoids
    // magnifying half-precision noise by differencing neighboring texels.
    float h = 0.105*sqrt(d.y) + 0.011*sqrt(d.x);
    float2 slope = d.zw * sqrt(4.3 / (0.19 + d.y));
    for (uint i=0; i<6; ++i) {
        float age = t - waves[i].z;
        if (age < 0.0 || age > 0.72) continue;
        float2 delta = uv*size - waves[i].xy;
        float r = length(delta);
        float phase = (r - age*0.58)*18.0;
        slope += delta/(r+0.002)*sin(phase*5.0)*gaussian(phase)
                 * waves[i].w * 0.52 * exp2(-age*4.8);
    }
    float lip = exp2(-2.1*max(0.0,d.x-0.78));
    float3 N = normalize(float3(slope*(1.0+lip*5.4),1.0));
    float3 I = normalize(float3(p*0.25,-1.0));
    float3 R = reflect(I,N);
    float cosine = saturate(-dot(I,N));
    float fresnel = 0.114 + 0.886*pow(1.0-cosine,5.0);
    float3 mirror = studio(R,t,day)*light;
    float3 T = refract(I,N,1.0/(1.48+0.19*w.z));
    float2 offset = T.xy*(h*2.7 + 0.18)/max(-T.z,0.18);
    float spread = 0.036 + 0.33*w.z;
    float3 transmitted = float3(
        cyclorama(p + offset*(1.0-spread),light,day).r,
        cyclorama(p + offset,light,day).g,
        cyclorama(p + offset*(1.0+spread),light,day).b);
#ifdef __METAL_VERSION__
    if (cameraAspect > 0.0) {
        float2 fit = float2(min(1.0,cameraAspect/aspect), min(1.0,aspect/cameraAspect));
        float2 lens = (uv - 0.5) * fit + 0.5;
        float2 bend = 0.54 * offset * fit / size;
        float3 image = float3(photo.sample(linearClamp,lens+bend*(1.0-spread)).r,
                              photo.sample(linearClamp,lens+bend).g,
                              photo.sample(linearClamp,lens+bend*(1.0+spread)).b);
        transmitted = mix(transmitted, image*image*light, 0.85);
        float3 reflection = float3(photo.sample(linearClamp,0.5+0.48*R.xy).rgb);
        mirror += reflection*reflection*light*0.56;
    }
#endif
    // Return light from the far interface, modulated by optical path length.
    float3 back = studio(reflect(T,float3(-N.xy,N.z)),t,day);
    float3 crystal = transmitted * float3(0.79,0.93,1.0) * (1.0 - 0.64*lip);
    crystal += back*light*float3(0.122,0.161,0.182);
    crystal += light * float3(0.29,0.53,0.72)*gaussian((cosine-0.57)*11.0);
    crystal *= 1.0 - day * (0.20 + 0.69*smoothstep(0.11,0.8,abs(R.y)));
    crystal += light*float3(0.28,0.50,0.69)*gaussian((R.y-0.14)*7.0)*smoothstep(0.4,1.0,R.x);
    crystal = mix(crystal,mirror,fresnel);

    float3 metalColor = mirror * float3(0.87,0.92,1.0) + 0.007;
    float3 film = 0.5 + 0.5*cos((1.9 + 1.8*cosine + 5.3*h + 0.31*R.x + 0.22*sin(t*0.5+p.y*6.0))
                                * float3(4.21,5.27,6.64));
    float3 prism = crystal*(0.44 + 1.3*film) + film*film*light*(0.13+0.22*abs(R.x));
    float3 phantom = crystal;
    if (w.w > 0.001) {
        float2 q = p*10.0 + T.xy*2.6;
        for (int k=1; k<=3; ++k) {
            q += sin(q.yx*1.23 + float2(0.74,-0.55)*t + float(k))*0.74;
        }
        float flow = gaussian(3.5*sin(q.x+q.y));
        float3 plasma = mix(float3(0.38,0.095,0.93),glow,0.5+0.5*sin(q.x-t*0.52));
        phantom = crystal*0.55 + light*plasma*(0.15+flow*1.8+lip*1.65);
    }
    float3 color = w.x*crystal + w.y*metalColor + w.z*prism + w.w*phantom;
    return half4(half3(develop(mix(bg,color,coverage))),1.0h);
}
