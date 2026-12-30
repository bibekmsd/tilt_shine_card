#version 460 core

// Holographic foil for tilt_shine_card.
// Outputs premultiplied colour; alpha controls how strongly the foil is
// blended onto the card.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;        // painted area in logical pixels
uniform vec2 uTilt;        // -1..1 on each axis
uniform float uOpacity;    // intensity * visibility, 0..1
uniform float uStripe;     // band width as a fraction of the card
uniform vec4 uColor0;
uniform vec4 uColor1;
uniform vec4 uColor2;
uniform vec4 uColor3;
uniform float uColorCount; // 1..4
uniform vec3 uLightColor;   // colour of the light, white by default

out vec4 fragColor;

vec3 colorAt(float i) {
  if (i < 0.5) return uColor0.rgb;
  if (i < 1.5) return uColor1.rgb;
  if (i < 2.5) return uColor2.rgb;
  return uColor3.rgb;
}

// Cyclic palette lookup: t in any range, wraps every 1.0.
vec3 palette(float t) {
  float n = max(uColorCount, 1.0);
  float s = fract(t) * n;
  float i = floor(s);
  float f = smoothstep(0.0, 1.0, s - i);
  float j = mod(i + 1.0, n);
  return mix(colorAt(i), colorAt(j), f);
}

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  vec2 p = uv * 2.0 - 1.0;

  // Diagonal rainbow bands that slide with the tilt.
  float stripe = max(uStripe, 0.02);
  float band = dot(p, vec2(0.8, 0.6)) / (stripe * 2.0);
  band += uTilt.x * 0.9 + uTilt.y * 0.55;
  // A slight wave so the foil does not look like flat stripes.
  band += 0.08 * sin(p.y * 6.0 + uTilt.x * 3.0) + 0.06 * sin(p.x * 9.0 - uTilt.y * 2.0);
  vec3 foil = palette(band);

  // Glare spot that follows the tilt.
  float d = length(p - uTilt * 0.85);
  float glare = 1.0 - smoothstep(0.0, 1.1, d);

  // Fine glitter that twinkles as the angle changes.
  float g = hash(floor(frag / 2.5));
  float twinkle = 0.5 + 0.5 * sin(g * 60.0 + (uTilt.x - uTilt.y) * 14.0);
  float glitter = step(0.965, g) * twinkle;

  vec3 color = foil + glare * 0.45 + glitter * 0.6;
  float alpha = clamp(uOpacity * (0.55 + 0.45 * glare + glitter * 0.4), 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
