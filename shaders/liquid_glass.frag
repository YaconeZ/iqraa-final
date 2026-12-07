#version 460 core
#include <flutter/runtime_effect.glsl>

// Flutter rellena uSize (primeros dos floats) y uTexture (el fondo) al usar
// ImageFilter.shader dentro de un BackdropFilter.
uniform vec2 uSize;
uniform float uRadius;    // radio de esquina (px físicos)
uniform float uBand;      // ancho de la franja de refracción en el borde (px)
uniform float uRefract;   // desplazamiento máximo en el borde (px)
uniform float uDisperse;  // dispersión cromática (fracción, ~0.04)
uniform sampler2D uTexture;

out vec4 fragColor;

float sdRoundBox(vec2 p) {
  vec2 b = 0.5 * uSize - vec2(uRadius);
  vec2 q = abs(p) - b;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - uRadius;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = frag - 0.5 * uSize;
  float d = sdRoundBox(p);

  // 0 en el interior, 1 en el borde: la refracción se concentra en el rim.
  float t = clamp(-d / uBand, 0.0, 1.0);
  float k = pow(1.0 - t, 3.0);

  vec2 e = vec2(1.0, 0.0);
  vec2 grad = vec2(sdRoundBox(p + e.xy) - sdRoundBox(p - e.xy),
                   sdRoundBox(p + e.yx) - sdRoundBox(p - e.yx));
  vec2 n = grad / max(length(grad), 1e-4);
  vec2 off = -n * k * uRefract;

  vec2 uvR = clamp((frag + off * (1.0 + uDisperse)) / uSize, 0.0, 1.0);
  vec2 uvG = clamp((frag + off) / uSize, 0.0, 1.0);
  vec2 uvB = clamp((frag + off * (1.0 - uDisperse)) / uSize, 0.0, 1.0);

  float r = texture(uTexture, uvR).r;
  float gC = texture(uTexture, uvG).g;
  float b = texture(uTexture, uvB).b;
  float a = texture(uTexture, uvG).a;
  fragColor = vec4(r, gC, b, a);
}
