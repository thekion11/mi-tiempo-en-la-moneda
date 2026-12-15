// Ruta nativa del pase de las voces regionales. Los comentarios «=» marcan la función de GDScript que se replica, operación por operación.
#include "nucleo_voz.h"

#include <cmath>

#include <godot_cpp/core/class_db.hpp>

#include "aritmetica.h"

using namespace godot;
using namespace nucleo;

static const int64_t VERSION_VOZ = 1; // sube cada vez que cambia la interfaz o el cálculo (sim/nativo.gd la exige igual)

void NucleoVoz::_bind_methods() {
	ClassDB::bind_method(D_METHOD("version"), &NucleoVoz::version);
	ClassDB::bind_method(D_METHOD("configurar", "cfg", "fijos", "nalc", "ids", "idx", "perfil"), &NucleoVoz::configurar);
	ClassDB::bind_method(D_METHOD("bases", "gi", "pe", "pin", "coalicion", "partido_base"), &NucleoVoz::bases);
	ClassDB::bind_method(D_METHOD("trato", "s", "reg", "pc", "k0", "ahora", "d", "cartas", "pe", "pin", "coalicion", "partido_base"), &NucleoVoz::trato);
	ClassDB::bind_method(D_METHOD("efectos", "s", "coalicion", "partido_base"), &NucleoVoz::efectos);
}

NucleoVoz::NucleoVoz() {
	k_etapa = String("etapa");
	k_gobierno = String("gobierno");
	k_detalle = String("detalle");
	k_id = String("id");
	k_region = String("region");
	k_categoria = String("categoria");
	k_ult = String("ult");
	k_cur = String("cur");
	k_g = String("g");
	k_a = String("a");
	k_gi = String("gi");
	s_vacio = String("");
	s_desc = String("descentralizacion");
}

int64_t NucleoVoz::version() const {
	return VERSION_VOZ;
}

static bool leer_num(const Dictionary &d, const char *k, double &v) {
	if (!d.has(k)) {
		return false;
	}
	v = d[k];
	return true;
}

bool NucleoVoz::configurar(const Dictionary &cfg, const Array &fijos, const PackedInt32Array &p_nalc, const PackedStringArray &p_ids,
		const Dictionary &p_idx, const Dictionary &perfil) {
	// = lo fijo que VozRegional.cargar deja en sus arreglos por puesto, y las lecturas de la sección hechas una vez. Falso si falta algo:
	// entonces se usa la ruta GDScript.
	listo = false;
	n = (int)p_ids.size();
	if (fijos.size() != 8 || p_nalc.size() != n || n == 0) {
		return false;
	}
	PackedFloat64Array ge = fijos[0], gn = fijos[1], gs = fijos[3], ae = fijos[4], an = fijos[5], as = fijos[7];
	PackedStringArray gp = fijos[2], ap = fijos[6];
	if (ge.size() != 2 * n || ae.size() % n != 0) {
		return false;
	}
	na = (int)(ae.size() / n);
	g_eco.assign(ge.ptr(), ge.ptr() + ge.size());
	g_inst.assign(gn.ptr(), gn.ptr() + gn.size());
	g_sens.assign(gs.ptr(), gs.ptr() + gs.size());
	a_eco.assign(ae.ptr(), ae.ptr() + ae.size());
	a_inst.assign(an.ptr(), an.ptr() + an.size());
	a_sens.assign(as.ptr(), as.ptr() + as.size());
	g_pid.clear();
	a_pid.clear();
	for (int64_t i = 0; i < gp.size(); i++) {
		g_pid.push_back(gp[i]);
	}
	for (int64_t i = 0; i < ap.size(); i++) {
		a_pid.push_back(ap[i]);
	}
	nalc.clear();
	for (int i = 0; i < n; i++) {
		nalc.push_back(p_nalc[i]);
		if (p_nalc[i] > na) {
			return false;
		}
	}
	ids = p_ids;
	idx = p_idx;
	cod_perfil = Dictionary();
	perfiles.clear();
	Array pk = perfil.keys();
	for (int64_t i = 0; i < pk.size(); i++) {
		Array x = perfil[pk[i]];
		Perfil p;
		p.signo = x[0];
		PackedInt32Array rs = x[1];
		for (int64_t j = 0; j < rs.size(); j++) {
			p.regiones.push_back(rs[j]);
		}
		cod_perfil[pk[i]] = (int64_t)perfiles.size();
		perfiles.push_back(p);
	}
	if (!cfg.has("trato") || !cfg.has("relacion") || !cfg.has("efectos") || !cfg.has("gira_carta")) {
		return false;
	}
	Dictionary t = cfg["trato"], r = cfg["relacion"], e = cfg["efectos"];
	gira = String(cfg["gira_carta"]);
	double aband = 0.0;
	bool ok = leer_num(t, "gira", t_gira) && leer_num(t, "carta_regional", t_carta) && leer_num(t, "descentralizacion", t_desc) &&
			leer_num(t, "perfil_golpe", t_golpe) && leer_num(t, "perfil_favor", t_favor) && leer_num(t, "tope_descentralizacion", t_tope_desc) &&
			leer_num(t, "alcalde_mult", t_alc) && leer_num(t, "tope_cartas", t_tope_c) && leer_num(t, "abandono", t_abandono) &&
			leer_num(t, "abandono_semanas", aband) && leer_num(r, "deriva", r_der) && leer_num(r, "base", r_base) &&
			leer_num(r, "distancia_max", r_dmax) && leer_num(r, "afinidad_k", r_afk) && leer_num(r, "aliado", r_aliado) &&
			leer_num(e, "aprobacion_k", e_ka) && leer_num(e, "peso_alcaldes", e_pa) && leer_num(e, "aprobacion_min", e_amin) &&
			leer_num(e, "coop_k", e_coopk) && leer_num(e, "coop_min", e_coopmin) && leer_num(e, "cohesion_k", e_cohk) &&
			leer_num(e, "cohesion_tope", e_cohtope);
	if (!ok) {
		return false;
	}
	t_aband_sem = (int64_t)t["abandono_semanas"]; // = int(t["abandono_semanas"])
	listo = true;
	return true;
}

bool NucleoVoz::aliado(const String &pid, const Dictionary &coalicion, const String &base) {
	// = VozRegional.aliado
	return pid != "" && (coalicion.has(pid) || pid == base);
}

PackedFloat64Array NucleoVoz::bases(const Array &gi, double pe, double pin, const Dictionary &coalicion, const String &partido_base) const {
	// = VozBases.calcular: relación de partida de los gobernadores en ejercicio y luego de los alcaldes.
	PackedFloat64Array res;
	res.resize((1 + na) * n);
	for (int x = 0; x < (1 + na) * n; x++) {
		bool es_gob = x < n;
		int j = es_gob ? 2 * x + (int)(int64_t)gi[x] : x - n;
		const String &pid = es_gob ? g_pid[j] : a_pid[j];
		if (pid == "") {
			res[x] = r_base;
			continue;
		}
		double de = (es_gob ? g_eco[j] : a_eco[j]) - pe;
		double di = (es_gob ? g_inst[j] : a_inst[j]) - pin;
		double af = 1.0 - clampf(std::sqrt(de * de + di * di) / r_dmax, 0.0, 1.0);
		res[x] = clampf(r_base + r_afk * (af - 0.5) * 2.0 + (aliado(pid, coalicion, partido_base) ? r_aliado : 0.0), 0.0, 100.0);
	}
	return res;
}

void NucleoVoz::trato(const Dictionary &s_c, const Array &reg, const Array &pc, int64_t k0, int64_t ahora, const PackedFloat64Array &d0,
		const Dictionary &cartas, double pe, double pin, const Dictionary &coalicion, const String &partido_base) {
	// = VozRegional._pase desde el recorrido de las cartas nuevas (pc: sus posiciones en el registro; k0: la primera desde el cursor)
	// hasta la deriva de cada autoridad. d0: el trato por obras (VozRegional._contar_obras).
	Dictionary s = s_c;
	const Dictionary nada;
	std::vector<double> d(d0.ptr(), d0.ptr() + d0.size());
	std::vector<double> cartas_r(n, 0.0);
	double desc = 0.0;
	Array ult = s[k_ult];
	for (int64_t k = k0; k < pc.size(); k++) {
		const Dictionary a = reg[(int64_t)pc[k]];
		if (a[k_etapa] != k_gobierno) {
			continue;
		}
		const Dictionary det = a[k_detalle];
		String cid = det[k_id];
		Variant iv = idx.get(det.get(k_region, s_vacio), -1);
		int i = (int)(int64_t)iv;
		if (i >= 0) {
			ult[i] = ahora;
			if (cid == String(gira)) {
				d[i] += t_gira;
			} else {
				cartas_r[i] += t_carta;
			}
		}
		if (String(((Dictionary)cartas.get(cid, nada)).get(k_categoria, s_vacio)) == String(s_desc)) {
			desc += t_desc;
		}
		Variant pv = cod_perfil.get(cid, Variant());
		if (pv.get_type() != Variant::NIL) {
			const Perfil &pf = perfiles[(int64_t)pv];
			for (int j : pf.regiones) {
				d[j] += pf.signo < 0 ? t_golpe : t_favor;
			}
		}
	}
	s[k_cur] = reg.size();
	desc = minf(desc, t_tope_desc);
	Array gi = s[k_gi];
	PackedFloat64Array b = bases(gi, pe, pin, coalicion, partido_base);
	Array sg = s[k_g];
	Array sa = s[k_a];
	for (int i = 0; i < n; i++) {
		d[i] += minf(cartas_r[i], t_tope_c) + desc;
		if (ahora - (int64_t)ult[i] >= t_aband_sem) {
			d[i] += t_abandono;
		}
		double rg = (double)sg[i] + d[i] * g_sens[2 * i + (int)(int64_t)gi[i]];
		sg[i] = clampf(rg + (b[i] - rg) * r_der, 0.0, 100.0);
		for (int k = 0; k < nalc[i]; k++) {
			int j = na * i + k;
			double ra = (double)sa[j] + d[i] * t_alc * a_sens[j];
			sa[j] = clampf(ra + (b[n + j] - ra) * r_der, 0.0, 100.0);
		}
	}
}

Array NucleoVoz::efectos(const Dictionary &s, const Dictionary &coalicion, const String &partido_base) const {
	// = las cuentas de VozRegional._efectos: [deltas de aprobación por región, ¿alguno?, cooperación {región: fracción}, gobernadores
	// aliados, cambio de cohesión]. Aplicarlas sigue en GDScript.
	double c0 = r_base;
	Dictionary coop;
	double suma_al = 0.0;
	int64_t n_al = 0;
	PackedFloat64Array deltas;
	deltas.resize(n);
	bool hay = false;
	Array sg = s[k_g];
	Array sa = s[k_a];
	Array gi = s[k_gi];
	for (int i = 0; i < n; i++) {
		double x = ((double)sg[i] - c0) / c0;
		double xa = 0.0;
		int nl = nalc[i]; // (= la variable local na de _efectos)
		for (int k = 0; k < nl; k++) {
			xa += ((double)sa[nl * i + k] - c0) / c0;
		}
		xa /= (1.0 < (double)nl ? (double)nl : 1.0); // = maxf(1.0, float(na))
		double da = e_ka * (x + e_pa * xa);
		if (absf(da) >= e_amin) {
			deltas[i] = da;
			hay = true;
		}
		double cp = e_coopk * x;
		if (absf(cp) >= e_coopmin) {
			coop[ids[i]] = cp;
		}
		if (aliado(g_pid[2 * i + (int)(int64_t)gi[i]], coalicion, partido_base)) {
			suma_al += (double)sg[i];
			n_al += 1;
		}
	}
	double dc = 0.0;
	if (n_al > 0) {
		dc = clampf(e_cohk * (suma_al / (double)n_al - c0) / c0, -e_cohtope, e_cohtope);
	}
	Array res;
	res.append(deltas);
	res.append(hay);
	res.append(coop);
	res.append(n_al);
	res.append(dc);
	return res;
}
