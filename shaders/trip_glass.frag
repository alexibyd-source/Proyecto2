#include <flutter/runtime_effect.glsl>

uniform vec2 size;
uniform vec2 sceneSize;
uniform sampler2D scene;

out vec4 fragColor;

void main() {
  vec2 point = FlutterFragCoord().xy;
  vec2 halfSize = size * 0.5;
  float radius = min(27.0, min(halfSize.x, halfSize.y));
  vec2 rounded = abs(point - halfSize) - (halfSize - radius);
  vec2 outside = max(rounded, vec2(0.0));
  float distanceToEdge = radius - length(outside) - min(max(rounded.x, rounded.y), 0.0);
  vec2 normal = length(outside) > 0.0
      ? normalize(outside) * sign(point - halfSize)
      : vec2(0.0);

  // The lens is almost flat in the center and bends light most at its rim.
  float bevel = 1.0 - smoothstep(0.0, 21.0, distanceToEdge);
  vec2 offset = normal * (5.0 * bevel + 18.0 * bevel * bevel);
  float scale = max(size.x / sceneSize.x, size.y / sceneSize.y);
  vec2 sceneExtent = sceneSize * scale;
  vec2 uv = vec2(0.5) + (point - halfSize - offset) / sceneExtent;
  vec2 dispersion = normal * (2.1 * bevel) / sceneExtent;

  vec3 refracted = vec3(
    texture(scene, uv - dispersion).r,
    texture(scene, uv).g,
    texture(scene, uv + dispersion).b
  );
  vec3 tint = mix(vec3(0.035, 0.13, 0.16), vec3(0.065, 0.22, 0.23), point.y / size.y);
  vec3 color = mix(tint, refracted, 0.23 + 0.15 * bevel);
  float light = max(dot(normal, normalize(vec2(-0.55, -0.83))), 0.0);
  color += vec3(0.58, 0.78, 0.80) * light * bevel * bevel * 0.20;
  fragColor = vec4(color, 1.0);
}
