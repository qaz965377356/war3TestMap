#ifdef ANIME_OUTLINE_PASS
uniform float uOutlineWidth;
#ifndef ANIME_OUTLINE_DEPTH_BIAS
#define ANIME_OUTLINE_DEPTH_BIAS 0.0
#endif
#endif

varying vec3 vAnimeNormal;
varying vec3 vAnimeViewPosition;

void main()
{
    vec4 viewPosition = gl_ModelViewMatrix * gl_Vertex;
    vec3 viewNormal = gl_NormalMatrix * gl_Normal;
    float normalLength = length(viewNormal);
    if (normalLength > 0.0001)
    {
        viewNormal /= normalLength;
    }
    else
    {
        viewNormal = vec3(0.0, 0.0, 1.0);
    }

#ifdef ANIME_OUTLINE_PASS
    // Expand in clip space so the outline stays close to a constant screen width.
    vec4 clipPosition = gl_ProjectionMatrix * viewPosition;
    vec2 projectedNormal = (gl_ProjectionMatrix * vec4(viewNormal, 0.0)).xy;
    vec2 projectionScale = max(
        abs(vec2(gl_ProjectionMatrix[0][0], gl_ProjectionMatrix[1][1])),
        vec2(0.0001));
    float viewportAspect = projectionScale.y / projectionScale.x;
    vec2 pixelNormal = projectedNormal * vec2(viewportAspect, 1.0);
    float pixelNormalLength = length(pixelNormal);
    if (pixelNormalLength > 0.0001)
    {
        pixelNormal /= pixelNormalLength;
        vec2 ndcNormal = pixelNormal * vec2(1.0 / viewportAspect, 1.0);
        clipPosition.xy += ndcNormal * clipPosition.w * uOutlineWidth;
    }
    gl_Position = clipPosition;
    gl_Position.z += gl_Position.w * ANIME_OUTLINE_DEPTH_BIAS;
#else
    gl_Position = gl_ModelViewProjectionMatrix * gl_Vertex;
#endif

    vAnimeNormal = viewNormal;
    vAnimeViewPosition = viewPosition.xyz;

    // Preserve Warcraft's texture animation matrices for the active layer.
    gl_TexCoord[0] = gl_TextureMatrix[0] * gl_MultiTexCoord0;
    gl_TexCoord[1] = gl_TextureMatrix[1] * gl_MultiTexCoord1;
    gl_TexCoord[2] = gl_TextureMatrix[2] * gl_MultiTexCoord2;
    gl_TexCoord[3] = gl_TextureMatrix[3] * gl_MultiTexCoord3;
    gl_FrontColor = gl_Color;
    gl_BackColor = gl_Color;
}
