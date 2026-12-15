// Ruta nativa de los recorridos por región (Regiones.aplicar_delta y Regiones.revertir). Los comentarios «=» marcan el código de
// GDScript que se replica, operación por operación.
#include "nucleo_regiones.h"

#include <godot_cpp/core/class_db.hpp>

#include "aritmetica.h"

using namespace godot;
using namespace nucleo;

static const int64_t VERSION_REGIONES = 1; // sube cada vez que cambia la interfaz o el cálculo (sim/nativo.gd la exige igual)

void NucleoRegiones::_bind_methods() {
	ClassDB::bind_method(D_METHOD("version"), &NucleoRegiones::version);
	ClassDB::bind_method(D_METHOD("delta", "a", "w", "p", "d", "ir", "derrame", "cota", "antes", "frenado"), &NucleoRegiones::delta);
	ClassDB::bind_method(D_METHOD("pisos", "a", "w", "p", "baja", "frenado"), &NucleoRegiones::pisos);
	ClassDB::bind_method(D_METHOD("revertir", "a", "w", "p", "sg", "ancla", "tasa", "cota", "antes", "frenado"), &NucleoRegiones::revertir);
	ClassDB::bind_method(D_METHOD("pisos_revertir", "nv", "a", "w", "p", "frenado"), &NucleoRegiones::pisos_revertir);
}

int64_t NucleoRegiones::version() const {
	return VERSION_REGIONES;
}

PackedFloat64Array NucleoRegiones::delta(const PackedFloat64Array &a, const PackedFloat64Array &w, const PackedFloat64Array &p, double d,
		int64_t ir, double derrame, double cota, bool antes, double frenado) const {
	// = el recorrido de Regiones.aplicar_delta: ir = -2 sin región objetivo (el mismo delta a todas); si no, la región ir (-1 si no
	// existe) recibe d y las demás d * derrame. Devuelve [aprobación de cada región..., suma ponderada, abajo (0/1), piso_frenado].
	int64_t n = a.size();
	PackedFloat64Array r;
	r.resize(n + 3);
	double *o = r.ptrw();
	const double *pa = a.ptr();
	const double *pw = w.ptr();
	const double *pp = p.ptr();
	bool abajo = false;
	double s = 0.0;
	bool baja = d < 0.0;
	double d_otras = d * derrame;
	for (int64_t i = 0; i < n; i++) {
		double v = clampf(pa[i] + (ir == -2 ? d : (i == ir ? d : d_otras)), 0.0, 100.0);
		if (v < cota) {
			abajo = true;
			if (antes) {
				double pi = pp[i];
				if (v < pi) { // el piso ideológico frena la caída
					frenado += baja ? (pi - v) * pw[i] : 0.0;
					v = pi;
				}
			}
		}
		o[i] = v;
		s += v * pw[i];
	}
	o[n] = s;
	o[n + 1] = abajo ? 1.0 : 0.0;
	o[n + 2] = frenado;
	return r;
}

PackedFloat64Array NucleoRegiones::pisos(const PackedFloat64Array &a, const PackedFloat64Array &w, const PackedFloat64Array &p, bool baja,
		double frenado) const {
	// = la segunda pasada de Regiones.aplicar_delta (pisos al día). Devuelve [aprobación..., suma ponderada, piso_frenado].
	int64_t n = a.size();
	PackedFloat64Array r;
	r.resize(n + 2);
	double *o = r.ptrw();
	const double *pa = a.ptr();
	const double *pw = w.ptr();
	const double *pp = p.ptr();
	double s = 0.0;
	for (int64_t i = 0; i < n; i++) {
		double v = pa[i];
		double pi = pp[i];
		if (v < pi) {
			frenado += baja ? (pi - v) * pw[i] : 0.0;
			v = pi;
		}
		o[i] = v;
		s += v * pw[i];
	}
	o[n] = s;
	o[n + 1] = frenado;
	return r;
}

PackedFloat64Array NucleoRegiones::revertir(const PackedFloat64Array &a, const PackedFloat64Array &w, const PackedFloat64Array &p,
		const PackedFloat64Array &sg, double ancla, double tasa, double cota, bool antes, double frenado) const {
	// = el recorrido de Regiones.revertir. Devuelve [valores nuevos..., suma ponderada, abajo (0/1), piso_frenado].
	int64_t n = a.size();
	PackedFloat64Array r;
	r.resize(n + 3);
	double *o = r.ptrw();
	const double *pa = a.ptr();
	const double *pw = w.ptr();
	const double *pp = p.ptr();
	const double *ps = sg.ptr();
	bool abajo = false;
	double s = 0.0;
	for (int64_t i = 0; i < n; i++) {
		double ai = pa[i];
		double nuevo = clampf(ai + (ancla + ps[i] - ai) * tasa, 0.0, 100.0);
		if (nuevo < cota) {
			abajo = true;
			if (antes) {
				double pi = pp[i];
				if (nuevo < pi) {
					frenado += nuevo < ai ? (pi - nuevo) * pw[i] : 0.0;
					nuevo = pi;
				}
			}
		}
		o[i] = nuevo;
		s += nuevo * pw[i];
	}
	o[n] = s;
	o[n + 1] = abajo ? 1.0 : 0.0;
	o[n + 2] = frenado;
	return r;
}

PackedFloat64Array NucleoRegiones::pisos_revertir(const PackedFloat64Array &nv, const PackedFloat64Array &a, const PackedFloat64Array &w,
		const PackedFloat64Array &p, double frenado) const {
	// = la segunda pasada de Regiones.revertir. Devuelve [valores nuevos..., suma ponderada, piso_frenado].
	int64_t n = nv.size();
	PackedFloat64Array r;
	r.resize(n + 2);
	double *o = r.ptrw();
	const double *pn = nv.ptr();
	const double *pa = a.ptr();
	const double *pw = w.ptr();
	const double *pp = p.ptr();
	double s = 0.0;
	for (int64_t i = 0; i < n; i++) {
		double nuevo = pn[i];
		double pi = pp[i];
		if (nuevo < pi) {
			frenado += nuevo < pa[i] ? (pi - nuevo) * pw[i] : 0.0;
			nuevo = pi;
		}
		o[i] = nuevo;
		s += nuevo * pw[i];
	}
	o[n] = s;
	o[n + 1] = frenado;
	return r;
}
