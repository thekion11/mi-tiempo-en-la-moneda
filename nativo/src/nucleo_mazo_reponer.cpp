// Reponer el mazo en C++ (NucleoMazo): = MotorMazo._reponer y MotorCartas.reales_para_mazo (sim/motor_mazo.gd, sim/motor_cartas.gd).
// El descarte disponible vuelve al mazo, entran las cartas diseñadas que no están en ninguna pila, un sorteo de cartas reales y se
// baraja con el RNG de la partida (las mismas llamadas a randi_range, en el mismo orden). Si algo no está en los índices compilados
// (una carta suelta de una prueba, un RNG que no es RandomNumberGenerator) se repone en GDScript, como antes (cb.reponer).
#include "nucleo_mazo.h"

#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>

using namespace godot;

// = is_same(a, b) para diccionarios (como en nucleo_mazo.cpp).
static inline bool mismo_d(const Dictionary &a, const Dictionary &b) {
	return *reinterpret_cast<void *const *>(a._native_ptr()) == *reinterpret_cast<void *const *>(b._native_ptr());
}

void NucleoMazo::configurar_reponer(Object *ix) {
	// Lee de IndicesCartas las cartas diseñadas (no_reales, nr_ids, nr_d) y las reales (reales, r_ids, r_cat, r_cond, r_cats).
	rp_ok = false;
	Array nr = ix->get("no_reales");
	PackedStringArray nids = ix->get("nr_ids");
	PackedInt32Array nd = ix->get("nr_d");
	Array re = ix->get("reales");
	PackedStringArray rids = ix->get("r_ids");
	PackedInt32Array rc = ix->get("r_cat");
	PackedByteArray rcond = ix->get("r_cond");
	Array rcats = ix->get("r_cats");
	int64_t nn = nr.size();
	int64_t nreal = re.size();
	if (nids.size() != nn || nd.size() != nn || rids.size() != nreal || rc.size() != nreal || rcond.size() != nreal) {
		return;
	}
	nr_v.assign(nn, -1);
	nr_dv.assign(nn, -1);
	nr_id.assign(nn, String());
	nr_c.assign(nn, Dictionary());
	for (int64_t i = 0; i < nn; i++) {
		nr_id[i] = nids[i];
		nr_c[i] = nr[i];
		nr_v[i] = buscar(nr_id[i]);
		nr_dv[i] = nd[i];
		if (nr_v[i] < 0 || nr_dv[i] >= (int32_t)dcart.size()) {
			return;
		}
	}
	r_cats.assign(rcats.size(), String());
	for (int64_t j = 0; j < rcats.size(); j++) {
		r_cats[j] = rcats[j];
	}
	r_v.assign(nreal, -1);
	r_dv.assign(nreal, -1);
	r_cat.assign(nreal, 0);
	r_co.assign(rcats.size(), -1);
	r_cond.assign(nreal, 0);
	r_id.assign(nreal, String());
	r_c.assign(nreal, Dictionary());
	for (int64_t i = 0; i < nreal; i++) {
		r_id[i] = rids[i];
		r_c[i] = re[i];
		r_v[i] = buscar(r_id[i]);
		r_cat[i] = rc[i];
		r_cond[i] = rcond[i];
		if (r_v[i] < 0 || r_cat[i] < 0 || r_cat[i] >= (int32_t)r_cats.size()) {
			return;
		}
		r_dv[i] = mismo_d(r_c[i], dcart[r_v[i]]) ? r_v[i] : -1; // = gabinete.disponible(reales[i]) con lo precalculado
	}
	for (int64_t j = 0; j < (int64_t)r_cats.size(); j++) { // categoría de una real -> su índice en cats (caché `co` de categoria_circula)
		for (int64_t k = 0; k < (int64_t)cats.size(); k++) {
			if (cats[k] == r_cats[j]) {
				r_co[j] = (int32_t)k;
				break;
			}
		}
	}
	rp_ok = true;
}

bool NucleoMazo::circula_real(Ctx &c, int i) {
	// = cat_ok[ix.r_cat[i]] de reales_para_mazo: MotorGabinete.categoria_circula, con la caché de DisponibilidadMazo._clase.
	int j = r_cat[i];
	int ic = r_co[j];
	if (ic < 0) {
		return (bool)c.cb->call(sn_circula, r_cats[j]);
	}
	if (co[ic] == 0) {
		co[ic] = (bool)c.cb->call(sn_circula, cats[ic]) ? 2 : 1;
	}
	return co[ic] == 2;
}

bool NucleoMazo::disp_real(Ctx &c, int i) {
	// = MotorGabinete.disponible(ix.reales[i]) dentro del contexto abierto (DisponibilidadMazo._disp para una carta del índice).
	if (r_dv[i] >= 0) {
		return disp_v(c, r_dv[i]);
	}
	return (bool)c.cb->call(sn_disponible, r_c[i]);
}

bool NucleoMazo::reponer(Ctx &c) {
	// = MotorMazo._reponer (con la disponibilidad ya preparada por el robo) y MotorCartas.reales_para_mazo(presentes).
	if (!rp_ok) {
		return (bool)c.cb->call(sn_reponer);
	}
	Object *ro = c.cb->call(sn_rng);
	RandomNumberGenerator *rng = Object::cast_to<RandomNumberGenerator>(ro);
	if (rng == nullptr) {
		return (bool)c.cb->call(sn_reponer);
	}
	Object *e = c.e;
	Array mano = e->get(sn_mano);
	Array mazo = e->get(sn_mazo);
	Array descarte = e->get(sn_descarte);
	size_t nd = dcart.size();
	// Antes de tocar nada: cada id de las pilas debe estar en la tabla (si no, GDScript).
	std::vector<int32_t> vdesc(descarte.size(), -1);
	rp_pres.assign(nd, 0);
	for (int64_t i = 0; i < mano.size(); i++) {
		Variant idv = Dictionary(mano[i]).get(k_id, Variant());
		int v = idv.get_type() == Variant::STRING ? buscar(idv) : -1;
		if (v < 0) {
			return (bool)c.cb->call(sn_reponer);
		}
		rp_pres[v] = 1;
	}
	std::vector<String> lista; // el mazo nuevo, antes de barajar
	lista.reserve(mazo.size() + descarte.size() + nr_v.size() + 32);
	for (int64_t i = 0; i < mazo.size(); i++) {
		String id = mazo[i];
		int v = buscar(id);
		if (v < 0) {
			return (bool)c.cb->call(sn_reponer);
		}
		rp_pres[v] = 1;
		lista.push_back(id);
	}
	for (int64_t i = 0; i < descarte.size(); i++) {
		int v = buscar(descarte[i]);
		if (v < 0) {
			return (bool)c.cb->call(sn_reponer);
		}
		vdesc[i] = v;
	}
	// El descarte disponible vuelve al mazo; el resto queda en el descarte.
	Array restos;
	for (int64_t i = 0; i < (int64_t)vdesc.size(); i++) {
		Variant idv = descarte[i];
		int v = vdesc[i];
		rp_pres[v] = 1;
		Dictionary carta = por_id.get(idv, Variant());
		bool ok = mismo_d(carta, dcart[v]) ? disp_v(c, v) : disp(c, carta);
		if (ok) {
			lista.push_back(idv);
		} else {
			restos.append(idv);
		}
	}
	descarte.assign(restos);
	// Diseñadas que no están en ninguna pila ni fueron ejecutadas.
	Dictionary ej = e->get(sn_ejec);
	rp_ej.assign(nd, 0);
	Array ejk = ej.keys();
	for (int64_t i = 0; i < ejk.size(); i++) {
		int v = ejk[i].get_type() == Variant::STRING ? buscar(ejk[i]) : -1;
		if (v >= 0) {
			rp_ej[v] = 1;
		}
	}
	std::vector<int32_t> nuevas;
	for (size_t i = 0; i < nr_v.size(); i++) {
		int v = nr_v[i];
		if (rp_pres[v] || rp_ej[v]) {
			continue;
		}
		bool ok = nr_dv[i] < 0 ? disp(c, nr_c[i]) : disp_v(c, nr_dv[i]);
		if (ok) {
			lista.push_back(nr_id[i]);
			nuevas.push_back(v);
		}
	}
	for (int32_t v : nuevas) { // con las diseñadas recién sumadas, presentes = las apartadas de reales_para_mazo
		rp_pres[v] = 1;
	}
	// reales_para_mazo: sorteo sin reposición de ~30 pruebas; si casi nada es elegible, barrido completo.
	int64_t k = (int64_t)lm_d.get(k_reales_en_mazo, 15);
	int64_t n = (int64_t)r_v.size();
	if (n > 0 && k > 0) {
		rp_vis.assign(n, 0);
		rp_res.assign(nd, 0);
		std::vector<int32_t> res;
		int64_t intentos = k * 40;
		while ((int64_t)res.size() < k && intentos > 0) {
			intentos -= 1;
			int64_t i = rng->randi_range(0, (int32_t)(n - 1));
			if (rp_vis[i]) {
				continue;
			}
			rp_vis[i] = 1;
			int v = r_v[i];
			if (rp_ej[v] || rp_pres[v]) {
				continue;
			}
			if (r_cond[i] == 0) {
				if (!circula_real(c, (int)i)) {
					continue;
				}
			} else if (!disp_real(c, (int)i)) {
				continue;
			}
			res.push_back((int32_t)i);
			rp_res[v] = 1;
		}
		if ((int64_t)res.size() < k) {
			std::vector<int32_t> libres;
			for (int64_t i = 0; i < n; i++) {
				int v = r_v[i];
				if (rp_ej[v] || rp_pres[v] || rp_res[v]) {
					continue;
				}
				if ((r_cond[i] == 0 && circula_real(c, (int)i)) || (r_cond[i] == 1 && disp_real(c, (int)i))) {
					libres.push_back((int32_t)i);
				}
			}
			for (int64_t t = (int64_t)libres.size() - 1; t > 0; t--) {
				int64_t j = rng->randi_range(0, (int32_t)t);
				std::swap(libres[t], libres[j]);
			}
			int64_t falta = k - (int64_t)res.size();
			for (int64_t t = 0; t < (int64_t)libres.size() && t < falta; t++) {
				res.push_back(libres[t]);
			}
		}
		for (int32_t i : res) {
			lista.push_back(r_id[i]);
		}
	}
	// Fisher-Yates con la semilla de la partida.
	for (int64_t i = (int64_t)lista.size() - 1; i > 0; i--) {
		int64_t j = rng->randi_range(0, (int32_t)i);
		std::swap(lista[i], lista[j]);
	}
	mazo.resize(lista.size());
	for (int64_t i = 0; i < (int64_t)lista.size(); i++) {
		mazo[i] = lista[i];
	}
	return !lista.empty();
}

Array NucleoMazo::incorporar(Object *e, Object *cb, const Array &ids) {
	// = MotorMazo.incorporar (_preparar_disp + _incorporar): las cartas disponibles de `ids` que no están en la mano ni fueron
	// ejecutadas pasan al tope del mazo. Devuelve las que entraron.
	Ctx c;
	c.e = e;
	c.cb = cb;
	de_motor(c);
	Array nuevas;
	if (ids.is_empty()) {
		return nuevas;
	}
	preparar(c);
	Dictionary ej = e->get(sn_ejec);
	Array mano = e->get(sn_mano);
	Array mazo = e->get(sn_mazo);
	Array descarte = e->get(sn_descarte);
	for (int64_t i = 0; i < ids.size(); i++) {
		String sid = ids[i];
		Variant cv = por_id.get(sid, Variant());
		if (cv.get_type() != Variant::DICTIONARY || ej.has(sid)) { // = not por_id.has(sid) or ejecutadas.has(sid)
			continue;
		}
		Dictionary carta = cv;
		int v = buscar(sid);
		bool ok = (v < 0 || !mismo_d(carta, dcart[v])) ? disp(c, carta) : disp_v(c, v);
		if (!ok) {
			continue;
		}
		bool en_mano = false;
		for (int64_t j = 0; j < mano.size(); j++) {
			if (Dictionary(mano[j]).get(k_id, Variant()) == Variant(sid)) {
				en_mano = true;
				break;
			}
		}
		if (en_mano) {
			continue;
		}
		mazo.erase(sid);
		descarte.erase(sid);
		mazo.append(sid);
		nuevas.append(sid);
	}
	return nuevas;
}

Variant NucleoMazo::por_hecho(Object *e, Object *cb, const PackedByteArray &ok) {
	// = la búsqueda de MazoAuxiliar.por_hecho: desde el tope del mazo, la primera carta disponible cuya categoría (índice en
	// IndicesCartas.cats) responde al hecho. "" si no hay; null si antes aparece una carta fuera del índice (la busca GDScript).
	Ctx c;
	c.e = e;
	c.cb = cb;
	de_motor(c);
	preparar(c);
	Array mazo = e->get(sn_mazo);
	for (int64_t i = mazo.size() - 1; i >= 0; i--) {
		String cid = mazo[i];
		int v = buscar(cid);
		if (v >= 0) {
			int ic = kcat[dk[v]]; // = info[cid] >> 1
			if (ic < 0 || ic >= ok.size() || ok[ic] == 0) {
				continue;
			}
		}
		Variant cv = por_id.get(cid, Variant());
		if (cv.get_type() != Variant::DICTIONARY) {
			continue;
		}
		if (v < 0) { // fuera del índice: su categoría puede no estar en IndicesCartas.cats
			return Variant();
		}
		Dictionary carta = cv;
		bool okd = mismo_d(carta, dcart[v]) ? disp_v(c, v) : disp(c, carta);
		if (okd) {
			return cid;
		}
	}
	return String();
}
