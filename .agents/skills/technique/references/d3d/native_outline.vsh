float4x4 gWorldViewProjection;
float4x4 gProjection;
float uOutlineWidth;

#ifndef OUTLINE_DEPTH_BIAS
#define OUTLINE_DEPTH_BIAS 0.0
#endif

struct VertexInput
{
    float3 position : POSITION;
    float3 normal : NORMAL;
    float2 texcoord : TEXCOORD0;
};

struct VertexOutput
{
    float4 position : POSITION;
    float4 color : COLOR0;
    float2 texcoord : TEXCOORD0;
};

VertexOutput main(VertexInput input)
{
    VertexOutput output;
#ifdef OUTLINE_PASS
    // Project a unit normal offset only to obtain the outline direction.
    // The final offset is applied in NDC space, so its screen-space width
    // stays constant as the camera moves closer to or farther from the model.
    float3 direction = input.normal;
    float normalLength = length(direction);
    if (normalLength > 0.00001)
    {
        direction /= normalLength;
    }
    else
    {
        // Keep malformed or synthetic meshes renderable when their normals
        // are missing or degenerate.
        direction = normalize(input.position.xyz);
    }
    float4 clipPosition = mul(
        float4(input.position, 1.0), gWorldViewProjection);
    float4 offsetClipPosition = mul(
        float4(input.position + direction, 1.0), gWorldViewProjection);
    float2 projectedDirection = offsetClipPosition.xy / offsetClipPosition.w
        - clipPosition.xy / clipPosition.w;
    // Convert the projected direction to pixel space before normalizing it.
    // The projection matrix contains the viewport aspect correction.
    float projectionScaleX = max(abs(gProjection._11), 0.0001);
    float projectionScaleY = max(abs(gProjection._22), 0.0001);
    float viewportAspect = projectionScaleY / projectionScaleX;
    float2 pixelDirection = projectedDirection * float2(viewportAspect, 1.0);
    float projectedLength = length(pixelDirection);
    if (projectedLength > 0.00001)
    {
        float2 ndcDirection = pixelDirection / projectedLength
            * float2(1.0 / viewportAspect, 1.0);
        clipPosition.xy += ndcDirection * clipPosition.w * uOutlineWidth;
    }
    // D3D9 uses a zero-to-one depth range in this renderer. A positive bias
    // moves the expanded outline farther from the camera and avoids z-fighting.
    clipPosition.z += clipPosition.w * OUTLINE_DEPTH_BIAS;
    output.position = clipPosition;
#else
    output.position = mul(
        float4(input.position, 1.0), gWorldViewProjection);
#endif
    // Warcraft III's model vertex declaration has no COLOR0 element.
    // Keep the outline alpha opaque and let the texture provide cutout alpha.
    output.color = float4(1.0, 1.0, 1.0, 1.0);
    output.texcoord = input.texcoord;
    return output;
}
