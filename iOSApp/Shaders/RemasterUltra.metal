#include <metal_stdlib>
using namespace metal;

struct VertexIn {
    float4 position [[attribute(0)]];
    float4 color [[attribute(1)]];
    float4 normal [[attribute(2)]];
    float2 uv [[attribute(3)]];
    float4 tangent [[attribute(4)]];
};
struct SceneUniforms {
    float4x4 model;
    float4x4 viewProjection;
    float4x4 lightViewProjection;
    float4 cameraFogDensity;
    float4 lightDirectionAmbient;
    float4 lightColor;
    float4 fogColor;
};
struct Varyings {
    float4 position [[position]];
    float4 color;
    float3 worldPosition;
    float3 normal;
    float3 tangent;
    float3 bitangent;
    float2 uv;
    float4 lightPosition;
};
struct MaterialUniforms {
    half4 baseColor;
    half metallic;
    half roughness;
    half normalScale;
    half specularScale;
};

vertex float4 shadowVertex(VertexIn v [[stage_in]],
                           constant SceneUniforms& u [[buffer(1)]]) {
    return u.lightViewProjection * u.model * v.position;
}

vertex Varyings remasterVertex(VertexIn v [[stage_in]],
                               constant SceneUniforms& u [[buffer(1)]]) {
    Varyings o;
    float4 world = u.model * v.position;
    float3 N = normalize((u.model * float4(v.normal.xyz, 0)).xyz);
    float3 T = normalize((u.model * float4(v.tangent.xyz, 0)).xyz);
    T = normalize(T - N * dot(N, T));
    o.position = u.viewProjection * world;
    o.worldPosition = world.xyz;
    o.normal = N;
    o.tangent = T;
    o.bitangent = normalize(cross(N, T)) * v.tangent.w;
    o.color = v.color;
    o.uv = v.uv;
    o.lightPosition = u.lightViewProjection * world;
    return o;
}

fragment half4 remasterFragment(
    Varyings in [[stage_in]],
    constant SceneUniforms& u [[buffer(1)]],
    constant MaterialUniforms& m [[buffer(2)]],
    texture2d<half> albedoMap [[texture(0)]],
    texture2d<half> normalMap [[texture(1)]],
    texture2d<half> specularMap [[texture(2)]],
    depth2d<float> shadowMap [[texture(3)]],
    texturecube<half> environmentMap [[texture(4)]],
    sampler materialSampler [[sampler(0)]],
    sampler shadowSampler [[sampler(1)]]) {

    half4 texel = albedoMap.sample(materialSampler, in.uv);
    half3 albedo = texel.rgb * half3(in.color.rgb) * m.baseColor.rgb;
    half3 mapN = normalMap.sample(materialSampler, in.uv).xyz * 2.0h - 1.0h;
    mapN.xy *= m.normalScale;
    half3 N = normalize(half3(in.tangent) * mapN.x +
                        half3(in.bitangent) * mapN.y +
                        half3(in.normal) * mapN.z);
    half3 V = normalize(half3(u.cameraFogDensity.xyz - in.worldPosition));
    half3 L = normalize(half3(-u.lightDirectionAmbient.xyz));
    half3 H = normalize(V + L);
    half specR = specularMap.sample(materialSampler, in.uv).r;
    half roughness = clamp(1.0h - specR * m.specularScale, 0.08h, 0.95h);
    half metallic = m.metallic;
    half ndl = max(dot(N, L), 0.0h);
    half ndv = max(dot(N, V), 0.001h);
    half ndh = max(dot(N, H), 0.0h);
    half a = roughness * roughness;
    half a2 = a * a;
    half d = ndh * ndh * (a2 - 1.0h) + 1.0h;
    half D = a2 / max(3.14159265h * d * d, 0.001h);
    half3 F0 = mix(half3(0.04h), albedo, metallic);
    half3 F = F0 + (1.0h - F0) * pow(1.0h - max(dot(H,V),0.0h), 5.0h);
    half k = (roughness + 1.0h);
    k = k*k/8.0h;
    half G = (ndv/(ndv*(1.0h-k)+k)) * (ndl/(ndl*(1.0h-k)+k));
    half3 specular = D * G * F / max(4.0h*ndv*ndl, 0.001h);
    half3 diffuse = (1.0h-F) * (1.0h-metallic) * albedo / 3.14159265h;

    float3 sc = in.lightPosition.xyz / max(in.lightPosition.w, 0.0001);
    sc = sc * 0.5 + 0.5;
    float visibility = 1.0;
    if (all(sc.xy >= 0.0) && all(sc.xy <= 1.0) && sc.z >= 0.0 && sc.z <= 1.0) {
        visibility = 0.0;
        float2 texelSize = 1.0 / float2(shadowMap.get_width(), shadowMap.get_height());
        for (int y=-1; y<=1; ++y) for (int x=-1; x<=1; ++x)
            visibility += shadowMap.sample_compare(shadowSampler,
                sc.xy + float2(x,y)*texelSize, sc.z - 0.0015);
        visibility /= 9.0;
    }
    half3 R = reflect(-V, N);
    half3 ibl = environmentMap.sample(materialSampler, float3(R), level(float(roughness) * 6.0)).rgb;
    half3 direct = (diffuse+specular) * half3(u.lightColor.xyz) * ndl * half(visibility);
    half3 hemi = albedo * mix(0.12h, 0.32h, saturate(N.y*0.5h+0.5h)) * half(u.lightDirectionAmbient.w);
    half3 color = direct + hemi + ibl * F;
    half fog = 1.0h - exp(-half(u.cameraFogDensity.w) * half(distance(u.cameraFogDensity.xyz,in.worldPosition)));
    color = mix(color, half3(u.fogColor.xyz), saturate(fog));
    return half4(color, half(texel.a));
}

struct PostVaryings {
    float4 position [[position]];
    float2 uv;
};
vertex PostVaryings fullscreenVertex(uint id [[vertex_id]]) {
    constexpr float2 p[3] = {float2(-1,-1),float2(3,-1),float2(-1,3)};
    constexpr float2 t[3] = {float2(0,1),float2(2,1),float2(0,-1)};
    PostVaryings o;
    o.position = float4(p[id],0,1);
    o.uv = t[id];
    return o;
}
fragment float4 acesFragment(PostVaryings in [[stage_in]],
                             texture2d<half> hdr [[texture(0)]],
                             texture2d<half> bloom [[texture(1)]],
                             sampler s [[sampler(0)]]) {
    float2 uv = in.uv;
    half3 c = hdr.sample(s,uv).rgb + bloom.sample(s,uv).rgb*0.65h;
    half3 mapped = saturate((c*(2.51h*c+0.03h))/(c*(2.43h*c+0.59h)+0.14h));
    mapped = pow(mapped, half3(1.0h/2.2h));
    return float4(float3(mapped),1.0);
}
