#include <metal_stdlib>
using namespace metal;

// Minimal shader entry points for the first Metal pipeline experiment.
// The current SwiftUI host only clears the view; this shader is not wired yet.
struct VertexOut {
    float4 position [[position]];
};

vertex VertexOut smokeTestVertex(uint vertexID [[vertex_id]]) {
    constexpr float2 positions[3] = {
        float2(0.0, 0.6),
        float2(-0.6, -0.6),
        float2(0.6, -0.6)
    };

    VertexOut out;
    out.position = float4(positions[vertexID], 0.0, 1.0);
    return out;
}

fragment float4 smokeTestFragment() {
    return float4(0.25, 0.65, 0.9, 1.0);
}
