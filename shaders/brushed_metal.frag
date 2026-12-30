#version 460 core

// Brushed metal for tilt_shine_card: hairlines along the card that stretch
// the highlight into a band across them. Outputs premultiplied colour. Two
// noise lookups per pixel, no loops.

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

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
             f.y);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag / uSize) * 2.0 - 1.0;

  // Long hairlines, one pixel high, with a coarser set beneath.
  float fine = noise(vec2(frag.x / 90.0, frag.y * 1.1));
  float coarse = noise(vec2(frag.x / 160.0 + 7.0, frag.y / 3.0));
  float grain = fine * 0.65 + coarse * 0.35;

  // Every line reflects at a slightly different place, so the band frays.
  float width = max(uStripe, 0.05) * 1.3;
  float s = p.x - uTilt.x * 1.1 + (grain - 0.5) * 0.5 + p.y * 0.12;
  float band = exp(-(s * s) / (width * width));
  float e = s + 1.1;
  float g = s - 1.1;
  float side = exp(-(e * e) / 0.12) + exp(-(g * g) / 0.12);
  float spec = clamp(band + 0.3 * side, 0.0, 1.0) * (1.0 - 0.25 * abs(uTilt.y - p.y * 0.4));
  vec3 color = mix(uColor2.rgb, uColor1.rgb, clamp(spec * 1.6, 0.0, 1.0));
  color = mix(color, uColor0.rgb, smoothstep(0.45, 1.0, spec));
  color *= 0.62 + 0.55 * grain;
  float alpha = uOpacity * (0.5 + 0.5 * spec);
  alpha = clamp(alpha, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
