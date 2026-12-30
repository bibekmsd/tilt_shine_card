#version 460 core

// Aurora for tilt_shine_card: curtains of light that wave as the card
// turns. Outputs premultiplied colour. A few sines per pixel, no loops.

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

  // Two curtains, at different depths: they slide apart with the angle.
  float x1 = p.x + 0.28 * sin(p.y * 2.4 + uTilt.y * 2.0) - uTilt.x * 0.55;
  float x2 = p.x * 1.2 + 0.34 * sin(p.y * 1.7 + 2.0 - uTilt.y * 2.6) + uTilt.x * 0.4;
  float a = pow(0.5 + 0.5 * sin(x1 * 4.2), 2.5);
  float b = pow(0.5 + 0.5 * sin(x2 * 3.1 + 1.7), 2.5);
  // Fine vertical rays.
  float rays = 0.82 + 0.18 * sin(x1 * 46.0 + sin(p.y * 3.0) * 2.0);
  // Bright below, fading out upwards.
  float fade = smoothstep(-1.1, 0.5, p.y) * (1.0 - 0.5 * smoothstep(0.6, 1.1, p.y));

  vec3 ca = palette(p.y * -0.22 + 0.1 + uTilt.x * 0.18);
  vec3 cb = palette(p.y * -0.22 + 0.55 - uTilt.y * 0.18);
  float sum = a + b;
  vec3 color = (ca * a + cb * b) / max(sum, 0.001) + 0.12;
  float alpha = uOpacity * clamp(sum, 0.0, 1.0) * rays * (0.25 + 0.75 * fade);
  alpha = clamp(alpha, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
