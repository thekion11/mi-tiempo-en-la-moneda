// Ruta nativa de las tensiones con los vecinos (el recorrido de MotorExterior.amanecer). Los comentarios «=» marcan el GDScript que se replica.
#include "nucleo_exterior.h"

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/string.hpp>

using namespace godot;

static const int64_t VERSION_EXTERIOR = 1; // sube cada vez que cambia la interfaz o el cálculo (sim/nativo.gd la exige igual)

void NucleoExterior::_bind_methods() {
	ClassDB::bind_method(D_METHOD("version"), &NucleoExterior::version);
	ClassDB::bind_method(D_METHOD("configurar", "cfg"), &NucleoExterior::configurar);
	ClassDB::bind_method(D_METHOD("tensiones", "ten", "lc", "hoy"), &NucleoExterior::tensiones);
}

NucleoExterior::NucleoExterior() {
	k_afin = String("afin");
	k_distante = String("distante");
}

int64_t NucleoExterior::version() const {
	return VERSION_EXTERIOR;
}

static bool es_num(const Variant &v) {
	return v.get_type() == Variant::INT || v.get_type() == Variant::FLOAT;
}

bool NucleoExterior::configurar(const Dictionary &c) {
	// = las lecturas de cfg() que hacen base(), nivel() y el recorrido de amanecer(), una vez. Falso si falta algo: ruta GDScript.
	listo = false;
	base_de = Dictionary();
	desde.clear();
	cap_nivel.clear();
	inv_nivel.clear();
	if (c.get("vecinos", Variant()).get_type() != Variant::DICTIONARY || c.get("niveles", Variant()).get_type() != Variant::ARRAY
			|| c.get("efectos_nivel", Variant()).get_type() != Variant::DICTIONARY || !es_num(c.get("deriva", Variant()))
			|| !es_num(c.get("base_afin", Variant())) || !es_num(c.get("base_distante", Variant()))) {
		return false;
	}
	Dictionary vec = c["vecinos"];
	Array isos = vec.keys();
	for (int64_t i = 0; i < isos.size(); i++) {
		Variant v = vec[isos[i]];
		if (v.get_type() != Variant::DICTIONARY || !es_num(Dictionary(v).get("base", Variant()))) {
			return false;
		}
		base_de[isos[i]] = (double)Dictionary(v)["base"];
	}
	deriva = (double)c["deriva"];
	base_afin = (double)c["base_afin"];
	base_distante = (double)c["base_distante"];
	Dictionary efn = c["efectos_nivel"];
	auto costo = [&efn](const Variant &id, double &cap, double &inv) -> bool { // = efectos_nivel.get(id, {}) y sus get(…, 0.0)
		Variant ef = efn.get(id, Dictionary());
		if (ef.get_type() != Variant::DICTIONARY) {
			return false;
		}
		Dictionary d = ef;
		Variant vc = d.get("capital", 0.0);
		Variant vi = d.get("inversion", 0.0);
		if (!es_num(vc) || !es_num(vi)) {
			return false;
		}
		cap = (double)vc;
		inv = (double)vi;
		return true;
	};
	Array niv = c["niveles"];
	for (int64_t i = 0; i < niv.size(); i++) {
		if (niv[i].get_type() != Variant::DICTIONARY) {
			return false;
		}
		Dictionary nv = niv[i];
		double cap = 0.0, inv = 0.0;
		if (!es_num(nv.get("desde", Variant())) || !costo(String(nv.get("id", Variant())), cap, inv)) {
			return false;
		}
		desde.push_back((double)nv["desde"]);
		cap_nivel.push_back(cap);
		inv_nivel.push_back(inv);
	}
	if (!costo(String("calma"), cap_calma, inv_calma)) {
		return false;
	}
	listo = true;
	return true;
}

PackedFloat64Array NucleoExterior::tensiones(Dictionary ten, const Dictionary &lc, int64_t hoy) {
	// = el primer recorrido de MotorExterior.amanecer: `for iso in ten` (deriva hacia base(iso) y costo de nivel(iso)). `lc` es la caché
	// MotorExterior._lc ya armada para cada iso (iso -> [[día, «afin»/«distante»], …]) y `hoy` = EleccionesVecinas._hoy(). Devuelve
	// [capital, inversión]; [] sin tocar nada si algún iso no está en los datos o en la caché (entonces sigue la ruta GDScript).
	PackedFloat64Array res;
	Array isos = ten.keys();
	const int64_t n = isos.size();
	for (int64_t i = 0; i < n; i++) {
		if (!base_de.has(isos[i]) || lc.get(isos[i], Variant()).get_type() != Variant::ARRAY) {
			return res;
		}
	}
	double cap = 0.0;
	double inv = 0.0;
	for (int64_t i = 0; i < n; i++) {
		const Variant &iso = isos[i];
		double t = (double)ten[iso];
		Array tab = lc[iso];
		int clave = 0; // = lider_clave(iso): 0 «actual», 1 «afin», 2 «distante» (la última elección ya votada manda)
		for (int64_t j = 0; j < tab.size(); j++) {
			Array x = tab[j];
			if ((int64_t)x[0] < hoy) {
				clave = x[1] == k_afin ? 1 : (x[1] == k_distante ? 2 : 3);
			}
		}
		double b = (double)base_de[iso] + (clave == 1 ? base_afin : (clave == 2 ? base_distante : 0.0)); // = base(iso)
		double nueva = t + (b - t) * deriva;
		ten[iso] = nueva;
		int nivel = -1; // = nivel(iso): el primero cuyo «desde» se alcanza; ninguno = «calma»
		for (size_t k = 0; k < desde.size(); k++) {
			if (nueva >= desde[k]) {
				nivel = (int)k;
				break;
			}
		}
		cap += nivel >= 0 ? cap_nivel[nivel] : cap_calma;
		inv += nivel >= 0 ? inv_nivel[nivel] : inv_calma;
	}
	res.append(cap);
	res.append(inv);
	return res;
}
