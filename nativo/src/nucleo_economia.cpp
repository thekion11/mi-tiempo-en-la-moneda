// Ruta nativa del paso semanal de la economía (MotorEconomia.amanecer). Los comentarios «=» marcan la línea de GDScript que se replica.
#include "nucleo_economia.h"

#include <cmath>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/string.hpp>

#include "aritmetica.h"

using namespace godot;
using namespace nucleo;

static const int64_t VERSION_ECONOMIA = 1; // sube cada vez que cambia la interfaz o el cálculo (sim/nativo.gd la exige igual)

void NucleoEconomia::_bind_methods() {
	ClassDB::bind_method(D_METHOD("version"), &NucleoEconomia::version);
	ClassDB::bind_method(D_METHOD("configurar", "cfg"), &NucleoEconomia::configurar);
	ClassDB::bind_method(D_METHOD("amanecer", "eco", "valores", "semilla", "gobierno"), &NucleoEconomia::amanecer);
}

NucleoEconomia::NucleoEconomia() {
	k_semana = String("semana");
	k_valores = String("valores");
	k_serie = String("serie");
	k_acum = String("acum");
	k_leyes_fiscales = String("leyes_fiscales");
	k_crecimiento = String("crecimiento");
	k_consumo = String("consumo");
	az.instantiate();
}

int64_t NucleoEconomia::version() const {
	return VERSION_ECONOMIA;
}

static bool es_num(const Variant &v) {
	return v.get_type() == Variant::INT || v.get_type() == Variant::FLOAT;
}

bool NucleoEconomia::configurar(const Dictionary &c) {
	// = MotorEconomia._preparar() y las lecturas de _cfg() del paso semanal y de recaudacion_semanal(), hechas una vez. Falso si falta algo o
	// tiene otro tipo: entonces se usa la ruta GDScript.
	listo = false;
	ids.clear();
	media.clear(); rev.clear(); ruido.clear(); mn.clear(); mx.clear(); p_apr.clear(); p_fis.clear(); en_w.clear();
	nz_apr.clear(); nz_fis.clear(); en_de.clear(); en_a.clear();
	const String claves_num[] = { "media", "reversion", "ruido", "min" };
	if (c.get("indicadores", Variant()).get_type() != Variant::ARRAY || c.get("enlaces", Variant()).get_type() != Variant::ARRAY
			|| c.get("efectos", Variant()).get_type() != Variant::DICTIONARY || c.get("recaudacion", Variant()).get_type() != Variant::DICTIONARY) {
		return false;
	}
	Array inds = c["indicadores"];
	Dictionary pos; // id -> última posición (= `pos` de _preparar, para los enlaces)
	Dictionary primera; // id -> primera posición (= _pos / _def)
	for (int64_t i = 0; i < inds.size(); i++) {
		if (inds[i].get_type() != Variant::DICTIONARY) {
			return false;
		}
		Dictionary ind = inds[i];
		for (const String &k : claves_num) {
			if (!es_num(ind.get(k, Variant()))) {
				return false;
			}
		}
		Variant mxv = ind.get("max", Variant());
		if (mxv.get_type() != Variant::NIL && !es_num(mxv)) {
			return false;
		}
		Variant id = String(ind.get("id", Variant()));
		if (!primera.has(id)) {
			primera[id] = (int64_t)ids.size();
		}
		pos[id] = (int64_t)ids.size();
		ids.push_back(id);
		media.push_back((double)ind["media"]);
		rev.push_back((double)ind["reversion"]);
		ruido.push_back((double)ind["ruido"]);
		mn.push_back((double)ind["min"]);
		mx.push_back(mxv.get_type() == Variant::NIL ? INFINITY : (double)mxv); // = float(ind.get("max", INF))
	}
	Array enl = c["enlaces"];
	for (int64_t k = 0; k < enl.size(); k++) {
		Dictionary en = enl[k];
		Variant de = String(en.get("de", Variant()));
		Variant a = String(en.get("a", Variant()));
		if (!pos.has(de) || !pos.has(a) || !es_num(en.get("peso", Variant()))) {
			return false;
		}
		en_de.push_back((int)(int64_t)pos[de]);
		en_a.push_back((int)(int64_t)pos[a]);
		en_w.push_back((double)en["peso"]);
	}
	Dictionary ef = c["efectos"];
	if (ef.get("aprobacion", Variant()).get_type() != Variant::DICTIONARY || ef.get("fiscal", Variant()).get_type() != Variant::DICTIONARY
			|| !es_num(ef.get("tope_aprobacion", Variant())) || !es_num(ef.get("tope_fiscal", Variant())) || !es_num(ef.get("cada_semanas", Variant()))
			|| !es_num(c.get("semanas_informe", Variant())) || !es_num(c.get("puntos_serie", Variant()))) {
		return false;
	}
	Dictionary ea = ef["aprobacion"];
	Dictionary efi = ef["fiscal"];
	for (size_t i = 0; i < ids.size(); i++) {
		p_apr.push_back((double)ea.get(ids[i], 0.0));
		p_fis.push_back((double)efi.get(ids[i], 0.0));
		if (p_apr[i] != 0.0) {
			nz_apr.push_back((int)i);
		}
		if (p_fis[i] != 0.0) {
			nz_fis.push_back((int)i);
		}
	}
	tope_apr = (double)ef["tope_aprobacion"];
	tope_fis = (double)ef["tope_fiscal"];
	cada_semanas = (int64_t)ef["cada_semanas"];
	semanas_informe = (int64_t)c["semanas_informe"];
	puntos_serie = (int64_t)c["puntos_serie"];
	if (cada_semanas == 0 || !primera.has(k_crecimiento) || !primera.has(k_consumo)) {
		return false;
	}
	media_crec = media[(int64_t)primera[k_crecimiento]]; // = media("crecimiento")
	media_cons = media[(int64_t)primera[k_consumo]];
	Dictionary r = c["recaudacion"];
	const char *rk[] = { "fraccion_semanal", "peso_crecimiento", "peso_consumo", "actividad_min", "actividad_max", "tope_semanal" };
	for (const char *k : rk) {
		if (!es_num(r.get(k, Variant()))) {
			return false;
		}
	}
	r_frac = (double)r["fraccion_semanal"];
	r_pc = (double)r["peso_crecimiento"];
	r_pcons = (double)r["peso_consumo"];
	r_amin = (double)r["actividad_min"];
	r_amax = (double)r["actividad_max"];
	r_tope = (double)r["tope_semanal"];
	pre_h = -1;
	listo = !ids.empty();
	return listo;
}

double NucleoEconomia::recaudacion(const Dictionary &eco, const Dictionary &v) const {
	// = MotorEconomia.recaudacion_semanal()
	double base = (double)eco.get(k_leyes_fiscales, 0.0) * r_frac;
	if (base <= 0.0) {
		return 0.0;
	}
	double act = 1.0 + r_pc * ((double)v[k_crecimiento] - media_crec) + r_pcons * ((double)v[k_consumo] - media_cons);
	return minf(base * clampf(act, r_amin, r_amax), r_tope);
}

PackedFloat64Array NucleoEconomia::amanecer(Dictionary eco, Dictionary v, int64_t semilla, bool gobierno) {
	// = MotorEconomia.amanecer() desde `var semana := ...` hasta el acumulado. Devuelve [] si esta semana no se aplica nada, o
	// [aprobación, fiscal] acumulados que GDScript aplica con fx (MotorEconomia._aplicar_acumulado).
	PackedFloat64Array res;
	const size_t n = ids.size();
	int64_t semana = (int64_t)eco[k_semana] + 1;
	eco[k_semana] = semana;
	if (semilla != pre_sem || pre_h < 0) {
		pre_sem = semilla;
		pre_h = fnv32_mas_txt(fnv32_mas_int(FNV_BASE, semilla), ":"); // = Huella.fnv32("%d:" % semilla)
	}
	az->set_seed((uint64_t)fnv32_mas_txt(fnv32_mas_int(pre_h, semana), ":economia")); // = fnv32_mas(_pre_h, "%d:economia" % semana)
	std::vector<double> antes(n), ahora(n);
	for (size_t i = 0; i < n; i++) {
		antes[i] = (double)v[ids[i]];
	}
	for (size_t i = 0; i < n; i++) {
		double r = (double)az->randf_range(-ruido[i], ruido[i]);
		ahora[i] = antes[i] + (media[i] - antes[i]) * rev[i] + r;
	}
	for (size_t k = 0; k < en_de.size(); k++) {
		ahora[en_a[k]] += en_w[k] * (antes[en_de[k]] - media[en_de[k]]);
	}
	for (size_t i = 0; i < n; i++) {
		ahora[i] = clampf(ahora[i], mn[i], mx[i]);
		v[ids[i]] = ahora[i];
	}
	double apr = 0.0;
	double fis = 0.0;
	for (int i : nz_apr) {
		apr += (ahora[i] - media[i]) * p_apr[i];
	}
	for (int i : nz_fis) {
		fis += (ahora[i] - media[i]) * p_fis[i];
	}
	Array serie = eco[k_serie];
	if (semana - (int64_t)Dictionary(serie.back())[k_semana] >= semanas_informe) {
		Dictionary punto;
		punto[k_semana] = semana;
		punto[k_valores] = v.duplicate();
		serie.append(punto);
		while (serie.size() > puntos_serie) {
			serie.pop_front();
		}
	}
	if (!gobierno) {
		return res;
	}
	Array ac = eco[k_acum];
	ac[0] = (double)ac[0] + clampf(apr, -tope_apr, tope_apr);
	ac[1] = (double)ac[1] + clampf(fis, -tope_fis, tope_fis) + recaudacion(eco, v);
	if (semana % cada_semanas != 0) {
		return res;
	}
	apr = (double)ac[0];
	fis = (double)ac[1];
	Array cero;
	cero.append(0.0);
	cero.append(0.0);
	eco[k_acum] = cero;
	res.append(apr);
	res.append(fis);
	return res;
}
