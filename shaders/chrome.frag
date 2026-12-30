#version 460 core

// Chrome for tilt_shine_card: a mirror reflecting sky, horizon and ground,
// which roll as the card tilts. Outputs premultiplied colour. No loops, no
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

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag / uSize) * 2.0 - 1.0;

  // Where the mirrored view looks: a slightly wavy sheet bends the horizon.
  float bend = 0.13 * sin(p.x * 2.6 + uTilt.x * 2.4) + 0.05 * sin(p.x * 6.1 - uTilt.x);
  float y = p.y * 0.75 + p.x * 0.18 + bend - uTilt.y * 1.1 - uTilt.x * 0.35;

  vec3 sky = mix(uColor0.rgb, uColor1.rgb, smoothstep(-1.1, -0.05, y));
  vec3 ground = mix(uColor2.rgb, uColor3.rgb, smoothstep(0.0, 0.95, y));
  vec3 color = mix(sky, ground, smoothstep(-0.015, 0.015, y));
  // The sky glows just above the horizon, and the sun is a hard streak.
  color = mix(color, uColor0.rgb, 0.7 * exp(-abs(y + 0.07) * 16.0) * step(y, 0.0));
  float s = p.x + p.y * 0.35 - uTilt.x * 1.2;
  color += exp(-s * s * 26.0) * 0.4;
  float alpha = uOpacity;
  alpha = clamp(alpha, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
