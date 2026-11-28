uniform sampler2D CC_Texture0;
uniform vec4 uTextureModes;

varying vec3 vAnimeNormal;
varying vec3 vAnimeViewPosition;

#ifndef ANIME_ALPHA_THRESHOLD
#define ANIME_ALPHA_THRESHOLD 0.55
#endif

vec4 animeBaseColor()
{
    vec4 color = vec4(1.0);
    if (uTextureModes.x < 0.5)
    {
        color *= texture2D(CC_Texture0, gl_TexCoord[0].st);
    }
    color.a *= gl_Color.a;
    return color;
}

#ifdef ANIME_OUTLINE_PASS
uniform vec3 uOutlineColor;
uniform float uOutlineTwoSided;

void main()
{
    vec4 baseColor = animeBaseColor();
    if (baseColor.a < ANIME_ALPHA_THRESHOLD)
    {
        discard;
    }

    vec3 normal = normalize(vAnimeNormal);
    vec3 viewDirection = normalize(-vAnimeViewPosition);
    if (uOutlineTwoSided < 0.5
        && abs(dot(normal, viewDirection)) > 0.98)
    {
        discard;
    }

    gl_FragColor = vec4(uOutlineColor, baseColor.a);
}
#else
uniform vec3 uBaseColor;
uniform float uBandSoftness;
uniform vec3 uHighlightColor;
uniform float uHighlightThreshold;
uniform vec3 uLightDirection;
uniform vec3 uMidColor;
uniform vec3 uRimColor;
uniform float uRimPower;
uniform float uRimStrength;
uniform vec3 uShadowColor;
uniform float uShadowThreshold;
uniform vec3 uSpecularColor;
uniform float uSpecularPower;
uniform float uSpecularStrength;

void main()
{
    vec4 baseColor = animeBaseColor();
    if (baseColor.a < ANIME_ALPHA_THRESHOLD)
    {
        discard;
    }

    vec3 normal = normalize(vAnimeNormal);
    vec3 viewDirection = normalize(-vAnimeViewPosition);
    vec3 lightDirection = normalize(uLightDirection);
    float lightAmount = max(dot(normal, lightDirection), 0.0);
    float bandWidth = max(uBandSoftness, 0.0001);
    float shadowBand = smoothstep(
        uShadowThreshold - bandWidth,
        uShadowThreshold + bandWidth,
        lightAmount);
    float highlightBand = smoothstep(
        uHighlightThreshold - bandWidth,
        uHighlightThreshold + bandWidth,
        lightAmount);

    vec3 toonLight = mix(uShadowColor, uMidColor, shadowBand);
    toonLight = mix(toonLight, uHighlightColor, highlightBand);
    vec3 finalColor = baseColor.rgb * uBaseColor * toonLight;

    float rimAmount = 1.0 - max(dot(normal, viewDirection), 0.0);
    float rim = pow(clamp(rimAmount, 0.0, 1.0), max(uRimPower, 0.01));
    float rimPulse = 0.89 + 0.11 * (0.5 + 0.5 * CC_SinTime.w);
    finalColor += uRimColor * rim * uRimStrength * rimPulse;

    vec3 halfDirection = normalize(lightDirection + viewDirection);
    float specular = max(dot(normal, halfDirection), 0.0);
    specular = pow(specular, max(uSpecularPower, 1.0));
    finalColor += uSpecularColor * specular * uSpecularStrength;

    gl_FragColor = vec4(clamp(finalColor, 0.0, 1.0), baseColor.a);
}
#endif
