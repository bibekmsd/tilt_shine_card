#version 460 core

// Embossed foil for tilt_shine_card: a raised guilloche pattern, lit like
// relief. Outputs premultiplied colour. The height is evaluated three times
// per pixel; no loops, no textures. For your own artwork as relief, use the
// textured shader with a height map.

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

// Height of the pattern: rosettes on a grid of interlaced waves.
float relief(vec2 q) {
  vec2 c = mod(q, 64.0) - 32.0;
  float r = length(c);
  float a = atan(c.y, c.x + 0.0001);
  float petals = r - 17.0 - 5.0 * cos(a * 8.0);
  float rosette = 1.0 - smoothstep(0.0, 4.0, abs(petals));
  float ring = 1.0 - smoothstep(0.0, 3.0, abs(r - 7.0));
  float waves = 0.5 + 0.5 * sin(q.x * 0.55 + 2.2 * sin(q.y * 0.196));
  return max(max(rosette, ring), waves * 0.3 * smoothstep(20.0, 28.0, r));
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag / uSize) * 2.0 - 1.0;

  float h = relief(frag);
  vec2 slope = vec2(relief(frag + vec2(1.0, 0.0)) - h,
                    relief(frag + vec2(0.0, 1.0)) - h);
  vec3 n = normalize(vec3(-slope * 2.2, 1.0));
  vec3 l = normalize(vec3(uTilt * 1.3 - p * 0.55, 0.7));
  float flat_ = l.z;
  float lit = dot(n, l);
  vec3 half_ = normalize(l + vec3(0.0, 0.0, 1.0));
  float spec = pow(max(dot(n, half_), 0.0), 26.0);

  vec3 color = mix(uColor2.rgb, uColor1.rgb, clamp(0.5 + (lit - flat_) * 1.6 + h * 0.2, 0.0, 1.0));
  color = mix(color, uColor0.rgb, spec);
  color *= 0.55 + 0.55 * clamp(lit, 0.0, 1.0);
  float alpha = uOpacity * (0.55 + 0.25 * h + 0.4 * spec);
  alpha = clamp(alpha, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
