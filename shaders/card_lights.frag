#version 460 core

// The extra lights of a tilt_shine_card: up to four pools of light in one
// pass. Outputs premultiplied colour. No loops, no textures.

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
uniform vec4 uLight0;      // x and y (-1..1), elevation, radius
uniform vec4 uGlow0;       // colour and strength
uniform vec4 uLight1;
uniform vec4 uGlow1;
uniform vec4 uLight2;
uniform vec4 uGlow2;
uniform vec4 uLight3;
uniform vec4 uGlow3;

out vec4 fragColor;

// Adds one light to [sum]: colour in rgb, and in a what is left uncovered.
vec4 add(vec4 sum, vec2 frag, vec4 light, vec4 glow) {
  if (glow.a <= 0.0) return sum;
  float side = min(uSize.x, uSize.y);
  vec2 d = (frag - (light.xy * 0.5 + 0.5) * uSize) / (side * light.w);
  float r2 = dot(d, d);
  // A wide pool, and the reflection of the lamp in its middle, which is
  // tighter the closer the lamp is.
  float wide = exp(-r2 * 2.6);
  float core = exp(-r2 * (6.0 + 8.0 / (0.3 + light.z)));
  float a = clamp(glow.a * (wide * 0.5 + core * 0.35), 0.0, 1.0);
  vec3 color = mix(glow.rgb, vec3(1.0), core * 0.25);
  return vec4(sum.rgb + color * a, sum.a * (1.0 - a));
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec4 sum = vec4(0.0, 0.0, 0.0, 1.0);
  sum = add(sum, frag, uLight0, uGlow0);
  sum = add(sum, frag, uLight1, uGlow1);
  sum = add(sum, frag, uLight2, uGlow2);
  sum = add(sum, frag, uLight3, uGlow3);
  float alpha = 1.0 - sum.a;
  fragColor = vec4(min(sum.rgb, vec3(alpha)), alpha);
}
