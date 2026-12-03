#include <flutter/runtime_effect.glsl>

uniform vec2 size;
uniform vec2 sceneSize;
uniform vec2 sceneOrigin;
uniform vec4 tint;
uniform float cornerRadius;
uniform sampler2D scene;

out vec4 fragColor;

void main() {
  vec2 point = FlutterFragCoord().xy;
  vec2 halfSize = size * 0.5;
  float radius = min(cornerRadius, min(halfSize.x, halfSize.y));
  vec2 rounded = abs(point - halfSize) - (halfSize - radius);
  vec2 outside = max(rounded, vec2(0.0));
  float distanceToEdge = radius - length(outside) - min(max(rounded.x, rounded.y), 0.0);
  vec2 normal = length(outside) > 0.0
      ? normalize(outside) * sign(point - halfSize)
      : (rounded.x > rounded.y ? vec2(sign(point.x - halfSize.x), 0.0)
                               : vec2(0.0, sign(point.y - halfSize.y)));

  // The lens is almost flat in the center and bends light most at its rim.
  float bevel = 1.0 - smoothstep(0.0, 21.0, distanceToEdge);
  vec2 offset = normal * (4.0 * bevel + 20.0 * bevel * bevel);
  vec2 uv = (sceneOrigin + point - offset) / sceneSize;
  vec2 dispersion = normal * (2.4 * bevel) / sceneSize;

  vec3 refracted = vec3(
    texture(scene, clamp(uv - dispersion, 0.0, 1.0)).r,
    texture(scene, clamp(uv, 0.0, 1.0)).g,
    texture(scene, clamp(uv + dispersion, 0.0, 1.0)).b
  );
  vec3 color = mix(refracted, tint.rgb, tint.a - 0.22 * bevel);
  float light = max(dot(normal, normalize(vec2(-0.55, -0.83))), 0.0);
  color += vec3(0.58, 0.78, 0.80) * light * bevel * bevel * 0.20;
  fragColor = vec4(color, 1.0);
}
