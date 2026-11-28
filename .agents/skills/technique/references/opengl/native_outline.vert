#ifdef OUTLINE_PASS
uniform float uOutlineWidth;
#ifndef OUTLINE_DEPTH_BIAS
#define OUTLINE_DEPTH_BIAS 0.0
#endif
#ifndef OUTLINE_FACING_THRESHOLD
#define OUTLINE_FACING_THRESHOLD 0.70
#endif
#endif

#ifdef OUTLINE_PASS
varying vec3 vOutlineNormal;
varying vec3 vOutlineViewPosition;
#endif

void main()
{
#ifdef OUTLINE_PASS
    // Build the outline in clip space so its width is measured in screen
    // pixels instead of model units. Multiplying by clip-space w cancels
    // perspective scaling, while the aspect correction keeps horizontal and
    // vertical pixels the same size.
    vec4 viewVertex = gl_ModelViewMatrix * gl_Vertex;
    vec3 viewNormal = gl_NormalMatrix * gl_Normal;
    float normalLength = length(viewNormal);
    if (normalLength > 0.0001)
    {
        viewNormal /= normalLength;
        vec4 clipVertex = gl_ProjectionMatrix * viewVertex;
        vec2 projectedNormal = (gl_ProjectionMatrix * vec4(viewNormal, 0.0)).xy;
        vec2 projectionScale = max(abs(vec2(gl_ProjectionMatrix[0][0], gl_ProjectionMatrix[1][1])), vec2(0.0001));
        float viewportAspect = projectionScale.y / projectionScale.x;
        vec2 pixelNormal = projectedNormal * vec2(viewportAspect, 1.0);
        float pixelNormalLength = length(pixelNormal);
        if (pixelNormalLength > 0.0001)
        {
            pixelNormal /= pixelNormalLength;
            vec2 ndcNormal = pixelNormal * vec2(1.0 / viewportAspect, 1.0);
            clipVertex.xy += ndcNormal * clipVertex.w * uOutlineWidth;
        }
        gl_Position = clipVertex;
    }
    else
    {
        gl_Position = gl_ProjectionMatrix * viewVertex;
    }

    vOutlineNormal = viewNormal;
    vOutlineViewPosition = viewVertex.xyz;
    // Move the expanded vertex away from the camera by a constant NDC/depth
    // buffer offset. In OpenGL's default depth range, increasing clip-space z
    // moves a vertex farther.
    gl_Position.z += gl_Position.w * OUTLINE_DEPTH_BIAS;
#else
    gl_Position = gl_ModelViewProjectionMatrix * gl_Vertex;
#endif

    // Preserve Warcraft's per-layer texture coordinates and texture matrices.
    // The fixed-function texture matrix is not applied by texture2D().
    gl_TexCoord[0] = gl_TextureMatrix[0] * gl_MultiTexCoord0;
    gl_TexCoord[1] = gl_TextureMatrix[1] * gl_MultiTexCoord1;
    gl_TexCoord[2] = gl_TextureMatrix[2] * gl_MultiTexCoord2;
    gl_TexCoord[3] = gl_TextureMatrix[3] * gl_MultiTexCoord3;
    gl_FrontColor = gl_Color;
    gl_BackColor = gl_Color;
}
