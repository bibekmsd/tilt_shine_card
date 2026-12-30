#version 460 core

// Carbon fibre for tilt_shine_card: a 2x2 twill whose two thread directions
// catch the light at different angles, under clear lacquer. Outputs
// premultiplied colour. No loops, no textures.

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

  const float THREAD = 7.0;
  vec2 cell = frag / THREAD;
  vec2 id = floor(cell);
  vec2 q = fract(cell) - 0.5;
  // Twill: each thread passes over two and under two, one step further on
  // every row.
  float over = step(1.5, mod(id.x + id.y, 4.0));

  // Threads are round, so they reflect along a line that moves with the
  // light; warp and weft react to different axes.
  float across = mix(q.y, q.x, over);
  float light = mix(uTilt.y - p.y * 0.35, uTilt.x - p.x * 0.35, over);
  float r = across * 1.7 - light * 0.8;
  float spec = exp(-r * r * 5.0);
  float round_ = 1.0 - 2.4 * across * across;
  float strands = 0.88 + 0.12 * sin(mix(frag.y, frag.x, over) * 3.1);

  vec3 color = mix(uColor1.rgb, uColor0.rgb, spec * 0.75) * round_ * strands;
  // Lacquer: a soft glare over the weave.
  vec2 d = p - uTilt * 0.9;
  float gloss = exp(-dot(d, d) * 1.8);
  color += uColor0.rgb * gloss * 0.35;
  float alpha = uOpacity;
  alpha = clamp(alpha, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
