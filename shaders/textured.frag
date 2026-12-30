#version 460 core

// Your own textures for tilt_shine_card: foil, normal, roughness, metallic
// and height maps, lit by the card's light. Outputs premultiplied colour.
// Missing maps are skipped. Maps are filtered here, because samplers may
// default to the nearest texel.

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
uniform float uElevation;  // distance of the light from the card
uniform float uHasFoil;
uniform float uHasNormal;
uniform float uHasRoughness;
uniform float uHasMetallic;
uniform float uHasHeight;
uniform float uNormalStrength;
uniform float uHeightScale;
uniform float uBaseRoughness;
uniform vec2 uFoilSize;      // sizes of the maps in texels
uniform vec2 uNormalSize;
uniform vec2 uRoughnessSize;
uniform vec2 uMetallicSize;
uniform vec2 uHeightSize;
uniform sampler2D uFoil;
uniform sampler2D uNormal;
uniform sampler2D uRoughness;
uniform sampler2D uMetallic;
uniform sampler2D uHeight;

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

// Bilinear filtering of a map with [size] texels at [uv], into [result].
// A macro, because Skia's shaders cannot take a sampler as a parameter.
#define SAMPLE(result, map, size, uv)                                    \
  {                                                                      \
    vec2 at = (uv) * (size) - 0.5;                                       \
    vec2 f = fract(at);                                                  \
    vec2 low = 0.5 / (size);                                             \
    vec2 lo = (floor(at) + 0.5) / (size);                                \
    vec2 hi = clamp(lo + 1.0 / (size), low, 1.0 - low);                  \
    lo = clamp(lo, low, 1.0 - low);                                      \
    result = mix(                                                        \
      mix(texture(map, lo), texture(map, vec2(hi.x, lo.y)), f.x),        \
      mix(texture(map, vec2(lo.x, hi.y)), texture(map, hi), f.x),        \
      f.y);                                                              \
  }

float heightAt(vec2 uv) {
  vec4 t;
  SAMPLE(t, uHeight, uHeightSize, uv)
  return t.r;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  vec2 p = uv * 2.0 - 1.0;

  // Slope of the surface, with y down like the screen.
  vec4 t;
  vec2 slope = vec2(0.0);
  if (uHasNormal > 0.5) {
    SAMPLE(t, uNormal, uNormalSize, uv)
    vec3 m = t.xyz * 2.0 - 1.0;
    slope += vec2(m.x, -m.y) / max(m.z, 0.15) * uNormalStrength;
  }
  if (uHasHeight > 0.5) {
    // One logical pixel to each side.
    vec2 d = 1.0 / uSize;
    slope -= vec2(
      heightAt(uv + vec2(d.x, 0.0)) - heightAt(uv - vec2(d.x, 0.0)),
      heightAt(uv + vec2(0.0, d.y)) - heightAt(uv - vec2(0.0, d.y))
    ) * 2.2 * uHeightScale;
  }
  vec3 n = normalize(vec3(slope, 1.0));

  float rough = uBaseRoughness;
  if (uHasRoughness > 0.5) {
    SAMPLE(t, uRoughness, uRoughnessSize, uv)
    rough = t.r;
  }
  float mask = 1.0;
  if (uHasMetallic > 0.5) {
    SAMPLE(t, uMetallic, uMetallicSize, uv)
    mask = t.r;
  }

  vec3 l = normalize(vec3(uTilt * 1.2 - p * 0.5, uElevation));
  vec3 h = normalize(l + vec3(0.0, 0.0, 1.0));
  float shininess = mix(140.0, 5.0, sqrt(clamp(rough, 0.0, 1.0)));
  float spec = pow(max(dot(n, h), 0.0), shininess) * mix(1.0, 0.45, rough);
  // Light and shade compared with a flat surface at the same place.
  float relief = dot(n, l) - l.z;
  vec3 tint = palette(dot(n.xy, vec2(0.35)) + dot(uTilt - p * 0.4, vec2(0.3, 0.2)));

  vec3 color;
  float alpha;
  if (uHasFoil > 0.5) {
    SAMPLE(t, uFoil, uFoilSize, uv)
    color = t.rgb * clamp(0.72 + relief * 0.9, 0.0, 1.4) + tint * spec * 0.8;
    color = clamp(color, 0.0, 1.0) * uLightColor;
    alpha = uOpacity * mask;
  } else {
    float light = clamp(max(relief, 0.0) * 0.7 + spec, 0.0, 1.0);
    float shade = clamp(max(-relief, 0.0) * 0.9, 0.0, 1.0) * (1.0 - light);
    alpha = clamp(light + shade, 0.0, 1.0);
    color = tint * uLightColor * light / max(alpha, 0.001);
    alpha *= uOpacity * mask;
  }
  fragColor = vec4(color * alpha, alpha);
}
