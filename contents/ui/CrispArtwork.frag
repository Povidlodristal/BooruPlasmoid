#version 440

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform Parameters {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 imageExtent;
    vec2 texelStep;
    float cornerRadius;
    float edgeFeather;
    float strength;
} effect;

layout(binding = 1) uniform sampler2D source;

void main()
{
    vec2 uv = qt_TexCoord0;
    vec2 horizontal = vec2(effect.texelStep.x, 0.0);
    vec2 vertical = vec2(0.0, effect.texelStep.y);
    vec4 center = texture(source, uv);
    vec4 neighbors = texture(source, uv - horizontal) + texture(source, uv + horizontal)
                   + texture(source, uv - vertical) + texture(source, uv + vertical);

    // Compare luminance after scaling. Ignore transparent neighbors and cap the
    // correction so strong edges do not acquire a bright or dark outline.
    vec3 rgb = center.rgb / max(center.a, 0.0001);
    vec3 average = neighbors.rgb / max(neighbors.a, 0.0001);
    float detail = dot(rgb - average, vec3(0.2126, 0.7152, 0.0722));
    rgb = clamp(rgb + clamp(effect.strength * detail, -0.07, 0.07), 0.0, 1.0);

    vec2 halfExtent = effect.imageExtent * 0.5;
    float radius = min(effect.cornerRadius, min(halfExtent.x, halfExtent.y));
    vec2 corner = abs((uv - vec2(0.5)) * effect.imageExtent) - halfExtent + radius;
    float distanceToEdge = length(max(corner, 0.0)) + min(max(corner.x, corner.y), 0.0) - radius;
    float coverage = 1.0 - smoothstep(-effect.edgeFeather, effect.edgeFeather, distanceToEdge);

    fragColor = vec4(rgb * center.a, center.a) * (coverage * effect.qt_Opacity);
}
