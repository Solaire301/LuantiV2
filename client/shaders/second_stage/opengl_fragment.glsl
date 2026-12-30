#define rendered texture0
#define bloom texture1

struct ExposureParams {
	float compensationFactor;
};

uniform sampler2D rendered;
uniform sampler2D bloom;

uniform vec2 texelSize0;

uniform ExposureParams exposureParams;
uniform lowp float bloomIntensity;
uniform lowp float saturation;

// ---------------------------------------------------------------
// Akathisie Visual Effects
// Einstellbar in minetest.conf:
//   akathisie_dither_strength = 6.0      (Standard: 6.0, stark: 10.0, aus: 0.0)
//   akathisie_ca_strength     = 0.004    (Standard: 0.004, stark: 0.01, aus: 0.0)
//   akathisie_ca_pulse        = 1.0      (Puls-Staerke beim Schwingen, 0.0 = aus)
// ---------------------------------------------------------------

uniform float dither_strength;   // akathisie_dither_strength
uniform float ca_strength;       // akathisie_ca_strength
uniform float ca_pulse;          // akathisie_ca_pulse
uniform float animationTimer;    // Zeit in Sekunden (eingebaut in Luanti)

CENTROID_ VARYING_ mediump vec2 varTexCoord;

#ifdef ENABLE_AUTO_EXPOSURE
VARYING_ float exposure;
#endif

// ---------------------------------------------------------------
// BLOOM
// ---------------------------------------------------------------
#ifdef ENABLE_BLOOM
vec4 applyBloom(vec4 color, vec2 uv)
{
	vec3 light = texture2D(bloom, uv).rgb;
#ifdef ENABLE_BLOOM_DEBUG
	if (uv.x > 0.5 && uv.y < 0.5)
		return vec4(light, color.a);
	if (uv.x < 0.5)
		return color;
#endif
	color.rgb = mix(color.rgb, light, bloomIntensity);
	return color;
}
#endif

// ---------------------------------------------------------------
// TONE MAPPING
// ---------------------------------------------------------------
#if ENABLE_TONE_MAPPING
highp vec3 uncharted2Tonemap(highp vec3 x)
{
	return ((x * (0.22 * x + 0.03) + 0.002) / (x * (0.22 * x + 0.3) + 0.06)) - 0.03333;
}

vec4 applyToneMapping(vec4 color)
{
	color = vec4(pow(color.rgb, vec3(2.2)), color.a);
	const float gamma = 1.6;
	const float exposureBias = 5.5;
	color.rgb = uncharted2Tonemap(exposureBias * color.rgb);
	vec3 whiteScale = vec3(1.036015346);
	color.rgb *= whiteScale;
	return vec4(pow(color.rgb, vec3(1.0 / gamma)), color.a);
}
#endif

// ---------------------------------------------------------------
// SATURATION
// ---------------------------------------------------------------
vec3 applySaturation(vec3 color, float factor)
{
	float brightness = dot(color, vec3(0.2125, 0.7154, 0.0721));
	return mix(vec3(brightness), color, factor);
}

// ---------------------------------------------------------------
// BAYER 8x8 DITHERING
// ---------------------------------------------------------------
float bayer8x8(highp vec2 pos) {
	int x = int(mod(pos.x, 8.0));
	int y = int(mod(pos.y, 8.0));
	float m[64];
	m[ 0]= 0.0; m[ 1]=32.0; m[ 2]= 8.0; m[ 3]=40.0; m[ 4]= 2.0; m[ 5]=34.0; m[ 6]=10.0; m[ 7]=42.0;
	m[ 8]=48.0; m[ 9]=16.0; m[10]=56.0; m[11]=24.0; m[12]=50.0; m[13]=18.0; m[14]=58.0; m[15]=26.0;
	m[16]=12.0; m[17]=44.0; m[18]= 4.0; m[19]=36.0; m[20]=14.0; m[21]=46.0; m[22]= 6.0; m[23]=38.0;
	m[24]=60.0; m[25]=28.0; m[26]=52.0; m[27]=20.0; m[28]=62.0; m[29]=30.0; m[30]=54.0; m[31]=22.0;
	m[32]= 3.0; m[33]=35.0; m[34]=11.0; m[35]=43.0; m[36]= 1.0; m[37]=33.0; m[38]= 9.0; m[39]=41.0;
	m[40]=51.0; m[41]=19.0; m[42]=59.0; m[43]=27.0; m[44]=49.0; m[45]=17.0; m[46]=57.0; m[47]=25.0;
	m[48]=15.0; m[49]=47.0; m[50]= 7.0; m[51]=39.0; m[52]=13.0; m[53]=45.0; m[54]= 5.0; m[55]=37.0;
	m[56]=63.0; m[57]=31.0; m[58]=55.0; m[59]=23.0; m[60]=61.0; m[61]=29.0; m[62]=53.0; m[63]=21.0;
	return (m[y * 8 + x] / 63.0) - 0.5;
}

vec3 applyDithering(vec3 color, highp vec2 frag_coord, float strength) {
	if (strength <= 0.0) return color;
	float threshold = bayer8x8(frag_coord);
	// strength: 6.0 = stark sichtbar, 1.0 = subtil wie Standard
	return color + vec3(threshold) * (strength / 255.0);
}

// ---------------------------------------------------------------
// CHROMATIC ABERRATION
// zum Bildrand staerker + pulsierend beim Kamera-Schwingen
// ---------------------------------------------------------------
vec3 applyCA(sampler2D tex, vec2 uv, float strength, float pulse) {
	if (strength <= 0.0) return texture2D(tex, uv).rgb;

	// Abstand vom Bildmittelpunkt (0.0 = Mitte, 1.0 = Ecke)
	vec2 center = uv - 0.5;
	float dist = length(center) * 2.0; // 0..1.41 normalisiert
	float vignette_ca = dist * dist;   // quadratisch = staerker zum Rand

	// Puls: sinusfoermiges Schwingen basierend auf animationTimer
	// Simuliert Kamera-Bewegungs-Unschaerfe
	float pulse_factor = 1.0 + pulse * abs(sin(animationTimer * 3.0)) * 0.5;

	float offset = strength * vignette_ca * pulse_factor;

	// RGB in verschiedene Richtungen verschieben
	vec2 dir = normalize(center + vec2(0.0001)); // Richtung vom Zentrum weg
	float r = texture2D(tex, uv + dir * offset).r;
	float g = texture2D(tex, uv).g;
	float b = texture2D(tex, uv - dir * offset).b;

	return vec3(r, g, b);
}

// ---------------------------------------------------------------
// MAIN
// ---------------------------------------------------------------
void main(void)
{
	vec2 uv = varTexCoord.st;

	// Chromatic Aberration zuerst (vor allem anderen)
	vec4 color;
#ifdef ENABLE_SSAA
	color = vec4(0.);
	for (float dx = 1.; dx < SSAA_SCALE; dx += 2.)
	for (float dy = 1.; dy < SSAA_SCALE; dy += 2.)
		color += texture2D(rendered, uv + texelSize0 * vec2(dx, dy)).rgba;
	color /= SSAA_SCALE * SSAA_SCALE / 4.;
	color.rgb = applyCA(rendered, uv, ca_strength, ca_pulse);
#else
	color.rgb = applyCA(rendered, uv, ca_strength, ca_pulse);
	color.a   = texture2D(rendered, uv).a;
#endif

	// Lineare Farbraum-Konvertierung
	color.rgb = pow(color.rgb, vec3(2.2));

#ifdef ENABLE_BLOOM_DEBUG
	if (uv.x > 0.5 || uv.y > 0.5)
#endif
	{
		color.rgb *= exposureParams.compensationFactor;
#ifdef ENABLE_AUTO_EXPOSURE
		color.rgb *= exposure;
#endif
	}

#ifdef ENABLE_BLOOM
	color = applyBloom(color, uv);
#endif

	color.rgb = clamp(color.rgb, vec3(0.), vec3(1.));

	// Zurueck in sRGB
	color.rgb = pow(color.rgb, vec3(1.0 / 2.2));

#ifdef ENABLE_BLOOM_DEBUG
	if (uv.x > 0.5 || uv.y > 0.5)
#endif
	{
#if ENABLE_TONE_MAPPING
		color = applyToneMapping(color);
#endif
		color.rgb = applySaturation(color.rgb, saturation);
	}

	// Bayer Dithering direkt vor finaler Ausgabe
	color.rgb = applyDithering(color.rgb, gl_FragCoord.xy, dither_strength);

	gl_FragColor = vec4(color.rgb, 1.0);
}
