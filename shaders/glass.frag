#version 460 core

// Glass for tilt_shine_card: a clear sheet with bright edges toward the
// light and window reflections that slide across. Outputs premultiplied
// colour. No loops, no textures.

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

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag / uSize) * 2.0 - 1.0;

  // Edges: a bright line where a border faces the light, a faint one on the
  // opposite side, where the light leaves the glass again.
  vec2 near = frag;
  vec2 far = uSize - frag;
  vec4 rim = exp(-vec4(near.x, far.x, near.y, far.y) / 5.0);
  vec4 toward = 0.35 + 0.65 * clamp(
    vec4(-uTilt.x, uTilt.x, -uTilt.y, uTilt.y) + 0.25, 0.0, 1.0);
  float edge = clamp(dot(rim, toward), 0.0, 1.0);

  // Two window reflections, a wide one and a narrow one.
  float s = dot(p, vec2(0.85, 0.52)) - dot(uTilt, vec2(1.2, 0.7));
  float width = max(uStripe, 0.05);
  float wide = smoothstep(-width, -width + 0.04, s) *
               (1.0 - smoothstep(width - 0.04, width, s));
  float n = s - width * 1.55;
  float thin = smoothstep(-width * 0.25, -width * 0.25 + 0.03, n) *
               (1.0 - smoothstep(width * 0.25 - 0.03, width * 0.25, n));
  float pane = (wide * 0.5 + thin * 0.32) * (0.75 - 0.25 * p.y);

  vec3 color = mix(uColor1.rgb, uColor0.rgb, clamp(pane * 2.0 + edge, 0.0, 1.0));
  float alpha = uOpacity * (0.07 + pane + edge * 0.95);
  alpha = clamp(alpha, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
