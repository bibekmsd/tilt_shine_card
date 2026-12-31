#version 460 core

// Used as a backdrop filter, not as a shine: it bends what is behind a glass
// card. The input covers the whole screen (or surface), so positions on the
// card come from the card's transform, which includes its perspective.

precision highp float;

#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;        // of the input in pixels; set by the engine
uniform vec3 uToCard0;     // rows of the projection from pixels to the card
uniform vec3 uToCard1;
uniform vec3 uToCard2;
uniform vec3 uToScreen0;   // and back
uniform vec3 uToScreen1;
uniform vec3 uToScreen2;
uniform vec2 uCard;        // size of the card
uniform vec4 uRadii;       // top left, top right, bottom right, bottom left
uniform vec2 uShift;       // displacement by the tilted plate
uniform float uBevel;      // width of the rounded border
uniform float uThickness;
uniform float uDispersion;

uniform sampler2D uBackdrop;

out vec4 fragColor;

const float kGlass = 1.5;

vec2 project(vec3 r0, vec3 r1, vec3 r2, vec2 p) {
  vec3 v = vec3(p, 1.0);
  return vec2(dot(r0, v), dot(r1, v)) / dot(r2, v);
}

// Distance to the outline, negative inside. [p] is from the card's center.
float outline(vec2 p) {
  float left = p.y < 0.0 ? uRadii.x : uRadii.w;
  float right = p.y < 0.0 ? uRadii.y : uRadii.z;
  float r = p.x < 0.0 ? left : right;
  vec2 q = abs(p) - uCard * 0.5 + r;
  return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

vec4 backdrop(vec2 card) {
  vec2 uv = project(uToScreen0, uToScreen1, uToScreen2, card) / uSize;
  uv = clamp(uv, vec2(0.0), vec2(1.0));
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif
  return texture(uBackdrop, uv);
}

void main() {
  vec2 card =
      project(uToCard0, uToCard1, uToCard2, FlutterFragCoord().xy);
  vec2 p = card - uCard * 0.5;

  // The border is a quarter circle: 1 at the outline, where the surface is
  // upright, and 0 where the flat part of the plate begins. This is also the
  // sine of the angle at which a ray from the viewer meets the surface.
  float s = clamp(1.0 + outline(p) / uBevel, 0.0, 1.0);
  vec2 gradient = vec2(outline(p + vec2(0.5, 0.0)) - outline(p - vec2(0.5, 0.0)),
                       outline(p + vec2(0.0, 0.5)) - outline(p - vec2(0.0, 0.5)));
  vec2 outward = gradient / max(length(gradient), 1e-4);

  // Snell's law: how far the ray has moved sideways, toward the middle, by
  // the time it leaves the plate.
  float bend = uThickness * tan(asin(s) - asin(s / kGlass));
  vec2 offset = uShift - outward * bend;

  vec4 color = backdrop(card + offset);
  if (uDispersion > 0.0) {
    // Glass bends blue more than red.
    float spread = uDispersion * 0.18;
    color.r = backdrop(card + offset * (1.0 - spread)).r;
    color.b = backdrop(card + offset * (1.0 + spread)).b;
  }
  fragColor = color;
}
