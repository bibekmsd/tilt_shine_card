#version 460 core

// Etched metal for tilt_shine_card: fine diagonal micro-ridges that split
// the light into colour, with crisp specular lines that move with the
// angle. Outputs premultiplied colour. A few sines per pixel, no loops,
// no textures.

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
uniform vec3 uLightColor;   // colour of the light, white by default

out vec4 fragColor;

const float TAU = 6.2831853;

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

  // Micro-ridges every 3 px along one diagonal, with a finer cross etch.
  float ridge = sin(dot(frag, vec2(0.7071, -0.7071)) * TAU / 3.0);
  float etch = sin(dot(frag, vec2(0.9285, 0.3714)) * TAU / 5.0);
  float crest = pow(max(ridge, 0.0), 6.0);

  // Bright lines where the surface faces the light; the main one sweeps
  // across as the card tilts, with two fainter echoes beside it.
  float width = max(uStripe, 0.05) * 0.35;
  float s = dot(p, vec2(0.8, 0.6)) - (uTilt.x * 1.1 + uTilt.y * 0.8);
  float line = exp(-(s * s) / (width * width));
  float e = abs(s) - width * 2.5;
  float echo = exp(-(e * e) / (width * width * 0.25));
  float spec = line + 0.45 * echo;

  // Diffraction: the colour shifts along the ridges with the angle.
  vec3 tint = palette(s * 0.8 + etch * 0.04 + dot(uTilt, vec2(0.5, 0.5)));
  vec3 color = mix(vec3(0.9), tint, 0.75) * (0.2 + spec) + crest * spec * 0.8;
  float alpha = clamp(
    uOpacity * (0.12 + 0.08 * crest + spec * (0.55 + 0.45 * crest)),
    0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
