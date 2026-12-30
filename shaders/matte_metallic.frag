#version 460 core

// Matte metallic for tilt_shine_card: sandblasted metal with a wide, soft
// highlight and fine grain. Outputs premultiplied colour. Two hashes per
// pixel, no loops.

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

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag / uSize) * 2.0 - 1.0;

  vec2 d = p - uTilt * 0.95;
  float soft = exp(-dot(d, d) * 0.7);
  float grain = hash(floor(frag));
  // Now and then a grain points at the light.
  float fleck = step(0.94, hash(floor(frag / 1.5) + 31.0)) * soft;
  vec3 color = mix(uColor2.rgb, uColor1.rgb, clamp(soft * 1.5, 0.0, 1.0));
  color = mix(color, uColor0.rgb, soft * soft * 0.7 + fleck * 0.35);
  color *= 0.88 + 0.2 * grain;
  float alpha = uOpacity * (0.4 + 0.6 * soft);
  alpha = clamp(alpha, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
