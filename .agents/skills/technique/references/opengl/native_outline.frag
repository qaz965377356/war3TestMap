#ifdef OUTLINE_PASS
uniform vec3 uOutlineColor;
uniform vec4 uTextureModes;
// Set by the native setup hook: 1 means the source layer had culling off.
uniform float uOutlineTwoSided;
varying vec3 vOutlineNormal;
varying vec3 vOutlineViewPosition;
#ifndef OUTLINE_FACING_THRESHOLD
#define OUTLINE_FACING_THRESHOLD 0.70
#endif
#ifndef OUTLINE_ALPHA_THRESHOLD
#define OUTLINE_ALPHA_THRESHOLD 0.75
#endif
#endif

void main()
{
#ifdef OUTLINE_PASS
    // Mode 2 means that the corresponding native texture stage is absent.
    // Transparent texture pixels do not contribute to the outline.
    float alpha = gl_Color.a;
    if (uTextureModes.x < 0.5)
    {
        alpha *= texture2D(CC_Texture0, gl_TexCoord[0].st).a;
    }
    if (uTextureModes.y < 0.5)
    {
        alpha *= texture2D(CC_Texture1, gl_TexCoord[1].st).a;
    }
    if (alpha < OUTLINE_ALPHA_THRESHOLD)
    {
        discard;
    }

    // Reject surfaces facing the camera. This keeps the inverted hull close
    // to the silhouette even when a native layer changes cull state.
    vec3 normal = normalize(vOutlineNormal);
    vec3 viewDirection = normalize(-vOutlineViewPosition);
    if (uOutlineTwoSided < 0.5 && abs(dot(normal, viewDirection)) > OUTLINE_FACING_THRESHOLD)
    {
        discard;
    }

    gl_FragColor = vec4(uOutlineColor, alpha);
#else
    gl_FragColor = vec4(1.0);
#endif
}
