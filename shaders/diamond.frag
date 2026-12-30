#version 460 core

// Diamond sparkle for tilt_shine_card: cut facets that flash one by one,
// with a little fire. Outputs premultiplied colour. No loops, no textures.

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

  // A lattice of square stones standing on their corners, each cut into
  // four facets.
  float cell = 24.0;
  vec2 g = vec2(frag.x + frag.y, frag.x - frag.y) * 0.7071 / cell;
  vec2 id = floor(g);
  vec2 q = fract(g) - 0.5;
  vec2 side = abs(q.x) > abs(q.y) ? vec2(sign(q.x), 0.0) : vec2(0.0, sign(q.y));
  float jitter = hash(id) - 0.5;
  vec2 facet = side * 0.75 + vec2(jitter, hash(id + 4.4) - 0.5) * 0.7;

  vec2 l = vec2(uTilt.x + uTilt.y, uTilt.x - uTilt.y) - p.yx * 0.3;
  float flash = pow(clamp(1.0 - length(facet - l * 0.8), 0.0, 1.0), 2.0);
  float table = 1.0 - smoothstep(0.16, 0.19, max(abs(q.x), abs(q.y)));
  float cut = 1.0 - smoothstep(0.0, 0.05, abs(abs(q.x) - abs(q.y)));
  float girdle = smoothstep(0.45, 0.5, max(abs(q.x), abs(q.y)));

  // A four-pointed glint on stones that point straight at the light.
  float star = pow(clamp(1.0 - abs(jitter * 2.0 - (uTilt.x + uTilt.y) * 0.6) * 3.0, 0.0, 1.0), 2.0);
  vec2 k = vec2(q.x + q.y, q.x - q.y) * 0.7071;
  float glint = star * clamp(0.012 / (abs(k.x * k.y) + 0.008) - 0.35, 0.0, 1.0) *
                (1.0 - smoothstep(0.1, 0.5, length(q)));

  vec3 fire = palette(hash(id + 9.2) + dot(facet, l));
  vec3 color = mix(fire, vec3(1.0), clamp(0.45 + flash + glint, 0.0, 1.0));
  float alpha = uOpacity * (0.1 + 0.85 * flash + 0.18 * table + 0.12 * cut +
                            0.12 * girdle + glint);
  alpha = clamp(alpha, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
