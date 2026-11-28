float4x4 gWorldViewProjection;
float4x4 gWorldView;
float4x4 gProjection;
float uOutlineWidth;

#ifndef ANIME_OUTLINE_DEPTH_BIAS
#define ANIME_OUTLINE_DEPTH_BIAS 0.0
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
    float3 normal : TEXCOORD1;
    float3 viewPosition : TEXCOORD2;
};

VertexOutput main(VertexInput input)
{
    VertexOutput output;
    float3 viewNormal = mul(float4(input.normal, 0.0), gWorldView).xyz;
    float normalLength = length(viewNormal);
    if (normalLength > 0.0001)
    {
        viewNormal /= normalLength;
    }
    else
    {
        viewNormal = float3(0.0, 0.0, 1.0);
    }

    float3 viewPosition = mul(float4(input.position, 1.0), gWorldView).xyz;
#ifdef ANIME_OUTLINE_PASS
    // Expand in clip space so the outline keeps a nearly constant screen width.
    float4 clipPosition = mul(float4(input.position, 1.0), gWorldViewProjection);
    float2 projectedNormal = mul(float4(viewNormal, 0.0), gProjection).xy;
    float projectionScaleX = max(abs(gProjection._11), 0.0001);
    float projectionScaleY = max(abs(gProjection._22), 0.0001);
    float viewportAspect = projectionScaleY / projectionScaleX;
    float2 pixelNormal = projectedNormal * float2(viewportAspect, 1.0);
    float pixelNormalLength = length(pixelNormal);
    if (pixelNormalLength > 0.0001)
    {
        pixelNormal /= pixelNormalLength;
        float2 ndcNormal = pixelNormal * float2(1.0 / viewportAspect, 1.0);
        clipPosition.xy += ndcNormal * clipPosition.w * uOutlineWidth;
    }
    // D3D9 uses a zero-to-one depth range. Move the expanded outline away
    // from the camera to avoid z-fighting with the toon pass.
    clipPosition.z += clipPosition.w * ANIME_OUTLINE_DEPTH_BIAS;
    output.position = clipPosition;
#else
    output.position = mul(float4(input.position, 1.0), gWorldViewProjection);
#endif

    output.color = float4(1.0, 1.0, 1.0, 1.0);
    output.texcoord = input.texcoord;
    output.normal = viewNormal;
    output.viewPosition = viewPosition;
    return output;
}
