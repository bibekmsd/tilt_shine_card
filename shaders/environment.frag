#version 460 core

// Environment reflections for tilt_shine_card: a mirror that is really
// turned with the card, so its surroundings slide past at twice the angle.
// The surroundings are an image, or a studio or sunset painted here.
// Outputs premultiplied colour. No loops.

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
uniform vec3 uAxisX;       // the card's axes on screen: x right, y down,
uniform vec3 uAxisY;       // z away from the viewer
uniform vec2 uShift;       // turns the surroundings, in radians
uniform float uKind;       // 0 studio, 1 sunset, 2 panorama, 3 picture
uniform float uRoughness;  // 0 mirror .. 1 satin
uniform float uFresnel;    // 0..1
uniform float uDistortion;
uniform float uZoom;
uniform vec2 uImageSize;   // in texels
uniform sampler2D uImage;

out vec4 fragColor;

const float PI = 3.14159265;

// A soft-edged box around [c] with half size [h] and edge [e].
float box(vec2 p, vec2 c, vec2 h, float e) {
  vec2 d = abs(p - c) - h;
  vec2 s = 1.0 - smoothstep(vec2(-e), vec2(e), d);
  return s.x * s.y;
}

// Repeats [x] every [period], centred on 0.
float around(float x, float period) {
  return x - period * floor(x / period + 0.5);
}

// The painted rooms, looking along [a]: yaw and pitch (down) in radians.
vec3 studio(vec2 a, float blur) {
  vec3 color = mix(uColor1.rgb * 0.55, uColor1.rgb, smoothstep(-1.3, 0.1, a.y));
  color = mix(color, uColor2.rgb, smoothstep(0.16 - blur, 0.24 + blur, a.y));
  // The floor picks up the lamps again.
  color += uColor1.rgb * 0.5 * exp(-abs(a.y - 0.42) * 5.0);
  float e = 0.012 + blur * 0.55;
  float dim = 1.0 / (1.0 + blur * 1.6);
  float x = around(a.x, PI);
  // A big softbox with a window cross, a tall strip and a small lamp.
  float big = box(vec2(x, a.y), vec2(-0.32, -0.26), vec2(0.2, 0.17), e);
  float cross = max(
    1.0 - smoothstep(0.004, 0.012 + blur, abs(x + 0.32)),
    1.0 - smoothstep(0.004, 0.012 + blur, abs(a.y + 0.26)));
  big *= 1.0 - 0.65 * cross * (1.0 - smoothstep(0.0, 0.35, blur));
  float strip = box(vec2(x, a.y), vec2(0.38, -0.08), vec2(0.035, 0.42), e);
  float lamp = box(vec2(x, a.y), vec2(0.86, -0.3), vec2(0.13, 0.05), e);
  float back = box(vec2(x, a.y), vec2(-1.05, -0.2), vec2(0.06, 0.32), e);
  float lit = clamp(big * 0.95 + strip + lamp * 0.8 + back * 0.8, 0.0, 1.0);
  return mix(color, uColor0.rgb, lit * dim);
}

vec3 sunset(vec2 a, float blur) {
  float h = a.y + 0.02;
  float x = around(a.x - 0.12, 2.0 * PI);
  vec3 sky = mix(uColor1.rgb, uColor2.rgb, smoothstep(0.0, 0.75, -h));
  // Long flat clouds, lit from below.
  float streak = sin(h * 34.0 + sin(x * 2.0) * 1.7) *
                 sin(h * 13.0 - x * 1.0 + 1.0) * sin(x * 3.0 + h * 9.0);
  float cloud = smoothstep(0.12, 0.6, streak) * smoothstep(-0.75, -0.12, h) *
                (1.0 - blur);
  sky = mix(sky, mix(uColor1.rgb, uColor0.rgb, 0.35), cloud * 0.55);
  float d = length(vec2(x, h + 0.13));
  sky += uColor0.rgb * exp(-d * 5.5) * 0.5;
  float e = 0.006 + blur * 0.3;
  sky = mix(sky, uColor0.rgb, 1.0 - smoothstep(0.085 - e, 0.085 + e, d));
  // The sea, with a glittering path under the sun.
  vec3 sea = mix(uColor1.rgb * 0.55, uColor3.rgb, smoothstep(0.0, 0.3, h));
  float ripple = 0.5 + 0.5 * sin(h * 95.0 / (1.0 + h * 2.5) + sin(x * 21.0) * 1.4);
  ripple = mix(ripple, 0.5, clamp(blur * 5.0, 0.0, 1.0));
  float path = exp(-abs(x) * (9.0 - 8.0 * clamp(h, 0.0, 0.9))) * exp(-h * 1.8);
  sea += uColor0.rgb * path * ripple * 0.85;
  return mix(sky, sea, smoothstep(-0.004 - blur * 0.3, 0.004 + blur * 0.3, h));
}

vec2 turned(vec2 cell) {
  // A panorama goes round; a picture is mirrored at its borders.
  if (uKind < 2.5) {
    return vec2(fract(cell.x), clamp(cell.y, 0.0, 1.0));
  }
  return 1.0 - abs(mod(cell, 2.0) - 1.0);
}

vec3 texel(vec2 at) {
  vec2 uv = turned(at / uImageSize);
  vec2 low = 0.5 / uImageSize;
  return texture(uImage, clamp(uv, low, 1.0 - low)).rgb;
}

// Filtered here, because samplers may default to the nearest texel.
vec3 image(vec2 uv) {
  vec2 at = uv * uImageSize - 0.5;
  vec2 f = fract(at);
  vec2 lo = floor(at) + 0.5;
  return mix(
    mix(texel(lo), texel(lo + vec2(1.0, 0.0)), f.x),
    mix(texel(lo + vec2(0.0, 1.0)), texel(lo + 1.0), f.x), f.y);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  float half_ = 0.5 * min(uSize.x, uSize.y);
  vec2 q = (frag - 0.5 * uSize) / half_;
  vec2 p = (frag / uSize) * 2.0 - 1.0;

  // The surface: slightly wavy, and rounded off toward the border.
  vec2 wave = vec2(
    sin(p.y * 2.7 + p.x * 1.3 + 0.6) + 0.4 * sin(p.y * 5.3 - p.x * 3.1),
    sin(p.x * 3.1 - p.y * 0.9 + 2.0) + 0.4 * sin(p.x * 5.9 + p.y * 2.3)
  ) * 0.045 * uDistortion;
  vec2 p2 = p * p;
  vec2 lens = p * (0.05 + 0.22 * p2 * p2 * p2) * uDistortion;
  vec2 slope = wave + lens;

  // From the viewer to this point of the card.
  vec3 view = normalize(uAxisX * q.x + uAxisY * q.y + vec3(0.0, 0.0, 4.2));
  // Away from the viewer, whichever side is seen, so both bulge outward.
  vec3 away = cross(uAxisX, uAxisY);
  if (dot(view, away) < 0.0) away = -away;
  vec3 normal = normalize(away - uAxisX * slope.x - uAxisY * slope.y);
  float facing = dot(view, normal);
  vec3 r = view - 2.0 * facing * normal;

  // With z toward the viewer's side, a flat card looks straight back.
  vec2 a = vec2(atan(r.x, -r.z), asin(clamp(r.y, -1.0, 1.0))) / uZoom + uShift;
  vec3 color;
  if (uKind < 0.5) {
    color = studio(a, uRoughness * uRoughness * 0.5);
  } else if (uKind < 1.5) {
    color = sunset(a, uRoughness * uRoughness * 0.5);
  } else if (uKind < 2.5) {
    color = image(vec2(0.5 + a.x / (2.0 * PI), 0.5 + a.y / PI)) * uColor0.rgb;
  } else {
    // The picture is 1.5 radians wide.
    color = image(0.5 + a / 1.5 * vec2(1.0, uImageSize.x / uImageSize.y)) *
            uColor0.rgb;
  }
  color = clamp(color, 0.0, 1.0);

  // Reflections are stronger at a flat angle and where the edge curves away.
  float edge = pow(p2.x * p2.x * p2.x + p2.y * p2.y * p2.y, 0.5);
  float graze = pow(clamp(1.0 - abs(facing), 0.0, 1.0), 1.5) * 1.6;
  float fresnel = clamp(edge * 0.75 + graze, 0.0, 1.0);
  float light = dot(color, vec3(0.299, 0.587, 0.114));
  // Bright things show through any varnish, dark ones only on a mirror.
  float cover = mix(0.5, 1.25, smoothstep(0.0, 0.95, light));
  cover *= mix(1.0, mix(0.7, 1.35, fresnel), uFresnel);
  float alpha = clamp(uOpacity * cover, 0.0, 1.0);
  fragColor = vec4(color * uLightColor * alpha, alpha);
}
