#version 460 core

// Galaxy foil for tilt_shine_card: a smooth holographic sweep under a dense
// field of glitter that catches the light at different angles. Outputs
// premultiplied colour. A handful of hashes per pixel, no loops, no
// textures.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;        // painted area in logical pixels
uniform vec2 uTilt;        // light position, -1..1 on each axis
uniform float uOpacity;    // intensity * visibility, 0..1
uniform float uStripe;     // sweep width as a fraction of the card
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

// Glitter flakes on a grid of [cell] pixels. Each flake has its own facet
// angle, so it flashes only when the light is near that angle.
vec4 glitter(vec2 frag, float cell, float threshold, vec2 light) {
  vec2 id = floor(frag / cell);
  float h = hash(id);
  float h2 = hash(id + 19.3);
  // Its own hash, so the facet does not depend on whether there is a flake.
  vec2 facet = vec2(hash(id + 5.7), h2) * 2.0 - 1.0;
  float flash = 1.0 - smoothstep(0.0, 0.8, length(facet - light * 0.9));
  // A round flake inside its cell.
  vec2 q = fract(frag / cell) - 0.5;
  float shape = 1.0 - smoothstep(0.15, 0.5, length(q));
  float v = step(threshold, h) * shape * flash;
  return vec4(palette(h2 + light.x * 0.3), v);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag / uSize) * 2.0 - 1.0;

  // Wide, soft colour sweep along the other diagonal from the holographic
  // bands, sliding with the tilt.
  float width = max(uStripe, 0.05) * 3.0;
  float t = dot(p, vec2(0.6, -0.8)) / width + uTilt.x * 0.7 - uTilt.y * 0.5;
  vec3 sweep = palette(t * 0.5);
  float sheen = 0.5 + 0.5 * cos((t - uTilt.x - uTilt.y) * 1.5708);

  vec4 fine = glitter(frag, 3.0, 0.55, uTilt);
  vec4 coarse = glitter(frag + 1.5, 6.0, 0.75, -uTilt.yx);
  float sparkle = clamp(fine.a + coarse.a, 0.0, 1.0);
  vec3 sparkleColor = mix(fine.rgb, coarse.rgb, coarse.a / max(sparkle, 1e-3));

  vec3 color = mix(sweep * (0.45 + 0.55 * sheen), sparkleColor + 0.35, sparkle);
  float alpha = clamp(uOpacity * (0.3 + 0.35 * sheen + sparkle), 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
