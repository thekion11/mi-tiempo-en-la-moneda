// Aritmética idéntica a la de GDScript (Godot 4.7): cada función repite, operación por operación y en double, lo que hace la
// función de GDScript del mismo nombre, para que la ruta nativa dé exactamente los mismos bits (docs/NATIVO.md).
// Se compila con -ffp-contract=off (sin FMA) y sin -ffast-math (nativo/SConstruct).
#pragma once

#include <cmath>
#include <cstdint>

#include <godot_cpp/variant/char_string.hpp>
#include <godot_cpp/variant/string.hpp>

namespace nucleo {

// clampf(x, a, b) = CLAMP de Godot: ((x < a) ? a : ((x > b) ? b : x)).
inline double clampf(double x, double a, double b) {
	return (x < a) ? a : ((x > b) ? b : x);
}

// minf(a, b) = MIN de Godot: (a < b) ? a : b.
inline double minf(double a, double b) {
	return (a < b) ? a : b;
}

// absf(x) = Math::abs(double) = fabs.
inline double absf(double x) {
	return std::fabs(x);
}

// snappedf(x, paso) = Math::snapped: floor(x / paso + 0.5) * paso (si paso != 0).
inline double snappedf(double x, double paso) {
	if (paso != 0) {
		x = std::floor(x / paso + 0.5) * paso;
	}
	return x;
}

// posmod(a, b) de enteros (Math::posmod): el resto con el signo de b.
inline int64_t posmod(int64_t a, int64_t b) {
	int64_t v = a % b;
	if ((v < 0 && b > 0) || (v > 0 && b < 0)) {
		v += b;
	}
	return v;
}

// Huella.fnv32_mas (sim/huella.gd): FNV-1a de 32 bits sobre los bytes UTF-8, siguiendo desde `h`.
inline int64_t fnv32_mas_bytes(int64_t h, const char *p, int64_t n) {
	for (int64_t i = 0; i < n; i++) {
		h = ((h ^ (int64_t)(uint8_t)p[i]) * 16777619) & 0xFFFFFFFF;
	}
	return h;
}

inline int64_t fnv32_mas(int64_t h, const godot::String &texto) {
	godot::CharString u = texto.utf8();
	return fnv32_mas_bytes(h, u.get_data(), u.length());
}

// Sigue el FNV con el entero escrito en decimal ("%d" de GDScript).
inline int64_t fnv32_mas_int(int64_t h, int64_t v) {
	char buf[24];
	int n = 0;
	uint64_t u = v < 0 ? (uint64_t)(-(v + 1)) + 1 : (uint64_t)v;
	char tmp[24];
	int k = 0;
	do {
		tmp[k++] = (char)('0' + (u % 10));
		u /= 10;
	} while (u != 0);
	if (v < 0) {
		buf[n++] = '-';
	}
	while (k > 0) {
		buf[n++] = tmp[--k];
	}
	return fnv32_mas_bytes(h, buf, n);
}

inline int64_t fnv32_mas_txt(int64_t h, const char *literal) {
	int64_t n = 0;
	while (literal[n] != 0) {
		n++;
	}
	return fnv32_mas_bytes(h, literal, n);
}

const int64_t FNV_BASE = 2166136261;

} // namespace nucleo
