#version 460 core

// Pearl for tilt_shine_card: milky, slow colour shifts that depend on the
// angle. Outputs premultiplied colour. A few sines per pixel, no loops.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;        // painted area in logical pixels
uniform vec2 uTilt;        // light position, -1..1 on each axis
uniform float uOpacity;    // intensity * visibility, 0..1
uniform float uStripe;     // highlight width as a fraction of the card
uniform vec4 uColor0;
uniform vec4 uColor1;
uniform vec4 uColor2;
uniform vec4 uColor3;
uniform float uColorCount; // 1..4
uniform vec3 uLightColor;  // colour of the light, white by default

out vec4 fragColor;

vec3 colorAt(float i) {
  if (i < 0.5) return uColor0.rgb;
  if (i < 1.5) return uColor1.rgb;
  if (i < 2.5) return uColor2.rgb;
  return uColor3.rgb;
}

vec3 palette(float t) {
  float n = max(uColorCount, 1.0);
  float s = fract(t) * n;
  float i = floor(s);
  float f = smoothstep(0.0, 1.0, s - i);
  return mix(colorAt(i), colorAt(mod(i + 1.0, n)), f);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag / uSize) * 2.0 - 1.0;

  // Slow swirls, like the layers of a shell, that drift with the angle.
  vec2 q = p + 0.25 * vec2(sin(p.y * 2.3 + uTilt.x * 2.0),
                           cos(p.x * 1.9 - uTilt.y * 2.0));
  float swirl = sin(q.x * 2.1 + q.y * 1.4) + 0.6 * sin(q.y * 3.1 - q.x);
  float d = length(p - uTilt * 0.9);
  vec3 tint = palette(swirl * 0.14 + d * 0.2 + dot(uTilt, vec2(0.45, 0.3)));
  float sheen = exp(-d * d * 0.8);
  vec3 color = mix(tint, vec3(1.0), 0.25 + 0.35 * sheen);
  float alpha = uOpacity * (0.45 + 0.55 * sheen);
  alpha = clamp(alpha, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
