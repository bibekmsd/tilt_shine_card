#version 460 core

// Cracked ice foil for tilt_shine_card: irregular shards, each reflecting
// at its own angle. Outputs premultiplied colour. A fixed 3x3 cell search
// per pixel, no textures.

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

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag / uSize) * 2.0 - 1.0;

  // Shards: the cells of a jittered grid (a Voronoi diagram).
  float cell = max(min(uSize.x, uSize.y) / 6.0, 12.0);
  vec2 g = frag / cell;
  vec2 base = floor(g);
  float first = 9.0;
  float second = 9.0;
  vec2 id = base;
  for (int y = -1; y <= 1; y++) {
    for (int x = -1; x <= 1; x++) {
      vec2 c = base + vec2(float(x), float(y));
      vec2 at = c + vec2(hash(c), hash(c + 17.7));
      vec2 r = at - g;
      float d = dot(r, r);
      if (d < first) {
        second = first;
        first = d;
        id = c;
      } else if (d < second) {
        second = d;
      }
    }
  }
  float crack = 1.0 - smoothstep(0.0, 0.09, sqrt(second) - sqrt(first));

  vec2 facet = vec2(hash(id + 3.1), hash(id + 8.6)) * 2.0 - 1.0;
  float face = dot(facet, uTilt * 1.4 - p * 0.5);
  float flash = pow(clamp(1.0 - abs(face - 0.25) * 1.3, 0.0, 1.0), 3.0);
  // Streaks inside each shard, at the shard's own angle.
  float streak = 0.5 + 0.5 * sin(dot(frag, normalize(facet + 0.01)) * 0.35 + face * 6.0);
  vec3 tint = palette(hash(id) + face * 0.45 + dot(p, facet) * 0.15);
  vec3 color = mix(tint, vec3(1.0), flash * 0.55 + crack * 0.4);
  float alpha = uOpacity * (0.22 + 0.7 * flash + 0.14 * streak + 0.3 * crack);
  alpha = clamp(alpha, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
