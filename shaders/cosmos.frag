#version 460 core

// Cosmos for tilt_shine_card: an iridescent nebula glow with twinkling
// starbursts. Outputs premultiplied colour; alpha controls how strongly the
// effect is blended onto the card. About 20 hashes per pixel, no textures.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;        // painted area in logical pixels
uniform vec2 uTilt;        // light position, -1..1 on each axis
uniform float uOpacity;    // intensity * visibility, 0..1
uniform float uStripe;     // glow size as a fraction of the card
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
  return mix(colorAt(i), colorAt(mod(i + 1.0, n)), f);
}

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  float a = hash(i);
  float b = hash(i + vec2(1.0, 0.0));
  float c = hash(i + vec2(0.0, 1.0));
  float d = hash(i + vec2(1.0, 1.0));
  return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Three octaves: enough for soft clouds, cheap enough for grids.
float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  for (int k = 0; k < 3; k++) {
    v += a * noise(p);
    p = p * 2.03 + vec2(1.7, 9.2);
    a *= 0.5;
  }
  return v;
}

// One star per cell for some cells: a bright core with four rays that
// twinkle as the angle changes.
float starburst(vec2 frag, float cell, float threshold, float phase) {
  vec2 id = floor(frag / cell);
  float h = hash(id);
  vec2 centre = (id + 0.25 + 0.5 * vec2(hash(id + 3.1), hash(id + 7.7))) * cell;
  vec2 q = abs(frag - centre) / cell;
  float core = 1.0 - smoothstep(0.0, 0.16, length(q));
  float rays = (1.0 - smoothstep(0.0, 0.05, min(q.x, q.y))) *
               (1.0 - smoothstep(0.0, 0.5, max(q.x, q.y)));
  float twinkle = 0.5 + 0.5 * sin(h * 80.0 + phase);
  return step(threshold, h) * (core + rays * 0.7) * twinkle * twinkle;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag / uSize) * 2.0 - 1.0;

  // Nebula: two cloud layers drifting against each other with the tilt.
  vec2 drift = uTilt * 0.35;
  float n1 = fbm(p * 1.6 + drift * 2.0);
  float n2 = fbm(p * 3.1 - drift * 3.0 + 4.0);
  float density = smoothstep(0.3, 0.85, n1 * 0.75 + n2 * 0.5);
  vec3 nebula = palette(n1 * 1.3 + n2 * 0.6 + dot(uTilt, vec2(0.4, 0.3)));

  // A soft glow where the light falls.
  // uStripe must be read: an unused uniform may be stripped, shifting the
  // shared 23-float uniform layout that the Dart side writes.
  float glow = 1.0 - smoothstep(0.0, 0.9 + uStripe, length(p - uTilt * 0.8));

  // Two star layers at different depths, so they slide apart as it tilts.
  float phase = uTilt.x * 11.0 - uTilt.y * 9.0;
  float stars = starburst(frag + uTilt * 6.0, 16.0, 0.9, phase) +
                0.6 * starburst(frag - uTilt * 3.0 + 7.0, 7.0, 0.95, phase * 1.7);

  vec3 color = nebula * (0.3 + 0.7 * density) + glow * 0.2 + vec3(stars);
  float alpha = clamp(
    uOpacity * (0.25 + 0.5 * density + 0.25 * glow + 0.9 * stars),
    0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
