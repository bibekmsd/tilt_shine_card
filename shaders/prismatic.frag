#version 460 core

// Prismatic foil for tilt_shine_card: hard-edged prism bars that each split
// the light into a full spectrum. Outputs premultiplied colour. No loops, no
// textures.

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

  // Bars along the diagonal, alternately facing left and right.
  float bar = 26.0;
  float s = dot(frag, vec2(0.8, 0.6)) / bar;
  float id = floor(s);
  float q = fract(s);
  float facing = mod(id, 2.0) * 2.0 - 1.0;
  float along = dot(p, vec2(-0.6, 0.8));

  float angle = dot(uTilt, vec2(0.9, 0.7)) * facing;
  vec3 color = palette(q * 0.55 + along * 0.4 + angle * 0.9 + id * 0.13);
  float lit = 0.5 + 0.5 * cos((along - angle * 1.6 + facing * 0.4) * 2.6);
  float ridge = 1.0 - smoothstep(0.0, 0.07, min(q, 1.0 - q));
  color = mix(color, vec3(1.0), ridge * 0.6 + lit * lit * 0.25);
  float alpha = uOpacity * (0.35 + 0.55 * lit + 0.25 * ridge);
  alpha = clamp(alpha, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
