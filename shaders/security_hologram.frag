#version 460 core

// Security hologram for tilt_shine_card: guilloche lines and a seal whose
// colours and shapes change with the angle, and artwork that shows only
// around one of them. Outputs premultiplied colour. No loops.

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;        // painted area in logical pixels
uniform vec2 uTilt;        // light position, -1..1 on each axis
uniform float uOpacity;    // intensity * visibility, 0..1
uniform float uStripe;     // band width as a fraction of the card
uniform vec4 uColor0;
uniform vec4 uColor1;
uniform vec4 uColor2;
uniform vec4 uColor3;
uniform float uColorCount; // 1..4
uniform vec3 uLightColor;  // colour of the light, white by default
uniform vec2 uCenter;      // of the seal, in logical pixels
uniform float uRadius;     // of the seal, in logical pixels
uniform float uSpacing;    // of the lines, in logical pixels
uniform float uReveal;     // of the hidden artwork, 0..1
uniform float uHasArtwork;
uniform vec2 uArtworkSize; // in texels
uniform sampler2D uArtwork;

out vec4 fragColor;

const float PI = 3.14159265;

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

// A line about a pixel wide wherever [x], in pixels, is a multiple of
// [every].
float line(float x, float every, float width) {
  float d = abs(x - every * floor(x / every + 0.5));
  return 1.0 - smoothstep(width * 0.5, width * 0.5 + 0.8, d);
}

// Distance to a segment.
float segment(vec2 p, vec2 a, vec2 b) {
  vec2 ab = b - a;
  return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}

// The built-in hidden artwork, in the unit circle: a shield with a check
// mark.
float shield(vec2 p) {
  float w = 0.6 * (1.0 - smoothstep(-0.15, 1.05, p.y) * smoothstep(-0.15, 1.05, p.y));
  float top = -0.62 - 0.07 * cos(p.x * PI / 0.6);
  float d = max(abs(p.x) - w, max(top - p.y, p.y - 0.8));
  float inside = 1.0 - smoothstep(-0.015, 0.015, d);
  float rim = 1.0 - smoothstep(0.02, 0.05, abs(d + 0.09));
  float check = min(
    segment(p, vec2(-0.25, -0.02), vec2(-0.06, 0.2)),
    segment(p, vec2(-0.06, 0.2), vec2(0.28, -0.28)));
  float mark = 1.0 - smoothstep(0.065, 0.095, check);
  return inside * max(max(rim, mark), 0.28);
}

vec4 texel(vec2 at) {
  vec2 low = vec2(0.5);
  return texture(uArtwork, clamp(at, low, uArtworkSize - low) / uArtworkSize);
}

// Filtered here, because samplers may default to the nearest texel.
float artwork(vec2 uv) {
  if (abs(uv.x - 0.5) > 0.5 || abs(uv.y - 0.5) > 0.5) return 0.0;
  vec2 at = uv * uArtworkSize - 0.5;
  vec2 f = fract(at);
  vec2 lo = floor(at) + 0.5;
  return mix(
    mix(texel(lo).r, texel(lo + vec2(1.0, 0.0)).r, f.x),
    mix(texel(lo + vec2(0.0, 1.0)).r, texel(lo + 1.0).r, f.x), f.y);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = (frag / uSize) * 2.0 - 1.0;
  float angle = uTilt.x * 0.9 + uTilt.y * 0.6;

  // Two families of waves that weave into each other over the whole card.
  float k = 2.0 * PI / (uSpacing * 11.0);
  float amp = uSpacing * 1.9;
  float up = frag.y + amp * sin(frag.x * k) + amp * 0.45 * sin(frag.x * k * 2.31 + 1.0);
  float down = frag.y - amp * sin(frag.x * k + 0.6) + amp * 0.45 * sin(frag.x * k * 1.73);
  float a = line(up, uSpacing, 0.7);
  float b = line(down, uSpacing, 0.7);
  // The two flash at different angles.
  float where_ = dot(p, vec2(0.55, 0.4));
  float flashA = 0.5 + 0.5 * cos(3.0 * (where_ - angle));
  float flashB = 0.5 + 0.5 * cos(3.0 * (where_ + angle) + 2.0);
  flashA *= flashA;
  flashB *= flashB;
  float ground = max(a * (0.3 + 0.7 * flashA), b * (0.3 + 0.7 * flashB));
  vec3 color = palette(where_ * 0.5 + angle * 0.8 + 0.12 * a);
  float cover = ground * 0.75 + 0.1 * flashA;

  if (uRadius > 1.0) {
    vec2 s = (frag - uCenter) / uRadius;
    float r = length(s);
    float t = atan(s.y, s.x);
    float disc = 1.0 - smoothstep(1.0 - 1.2 / uRadius, 1.0 + 1.2 / uRadius, r);
    float px = r * uRadius;

    // Rosettes: rings whose radius waves around the circle, twice, in
    // opposite phase.
    float swell = uSpacing * 1.5 * smoothstep(0.0, 0.5, r);
    float ringA = line(px + swell * sin(t * 12.0), uSpacing, 0.7);
    float ringB = line(px - swell * sin(t * 12.0), uSpacing, 0.7);
    // Diffraction: colour runs around the seal as the card turns, and
    // sectors light up one after the other.
    float sweep = 0.5 + 0.5 * cos(t * 2.0 - angle * 7.0);
    sweep = sweep * sweep * sweep;
    float rays = 0.5 + 0.5 * cos(t * 48.0 + r * 9.0);
    // A band of teeth around the rim that seems to turn.
    float band = smoothstep(0.8, 0.82, r) * (1.0 - smoothstep(0.97, 0.985, r));
    float teeth = smoothstep(-0.25, 0.25, cos(t * 36.0 + angle * 9.0 + r * 14.0));
    float inner = 1.0 - smoothstep(0.76, 0.78, r);
    float edge = line(px - uRadius * 0.985, uRadius * 4.0, 1.4) +
                 line(px - uRadius * 0.79, uRadius * 4.0, 1.0);

    float seal = inner * (max(ringA, ringB) * (0.4 + 0.5 * sweep) + sweep * (0.3 + 0.2 * rays));
    seal += band * (0.25 + 0.6 * teeth);
    seal = clamp(max(seal, edge), 0.0, 1.0);
    vec3 sealColor = palette(t / PI + r * 0.55 - angle * 1.3);
    sealColor = mix(sealColor, vec3(1.0), clamp(sweep * 0.35 * inner + edge * 0.5, 0.0, 1.0));

    if (uReveal > 0.001) {
      float hidden;
      if (uHasArtwork > 0.5) {
        // Fitted into the square inside the inner ring.
        vec2 fit = uArtworkSize / max(uArtworkSize.x, uArtworkSize.y);
        hidden = artwork(s / (1.08 * fit) + 0.5);
      } else {
        hidden = shield(s * 1.32);
      }
      hidden *= inner;
      // The rosettes give way to dark foil, on which the artwork shines
      // whatever the card's own colours are.
      vec3 foil = palette(s.y * 0.4 + s.x * 0.2 + angle * 0.8);
      float fine = 0.5 + 0.5 * cos(px * 2.0 * PI / 3.0);
      vec3 shown = mix(foil * (0.22 + 0.1 * fine), mix(foil, vec3(1.0), 0.72), hidden);
      sealColor = mix(sealColor, shown, inner * uReveal);
      seal = mix(seal, 1.2, inner * uReveal);
    }
    color = mix(color, sealColor, disc);
    cover = mix(cover, 0.12 + 0.88 * seal, disc);
  }

  float alpha = clamp(uOpacity * cover, 0.0, 1.0);
  fragColor = vec4(clamp(color, 0.0, 1.0) * uLightColor * alpha, alpha);
}
