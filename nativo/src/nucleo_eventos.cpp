// Rutas nativas del paso de eventos de la semana. Los comentarios «=» marcan la función de GDScript que se replica, operación por
// operación (mismo orden en double, mismas claves y tipos en los diccionarios, mismos hashes que sim/huella.gd).
#include "nucleo_eventos.h"

#include <algorithm>
#include <cmath>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>

#include "aritmetica.h"

using namespace godot;
using namespace nucleo;

static const int64_t VERSION_EVENTOS = 1; // sube cada vez que cambia la interfaz o el cálculo (sim/nativo.gd la exige igual)

// maxf(a, b) = MAX de Godot: a > b ? a : b.
static inline double maxf_(double a, double b) {
	return a > b ? a : b;
}

void NucleoEventos::_bind_methods() {
	ClassDB::bind_method(D_METHOD("version"), &NucleoEventos::version);
	ClassDB::bind_static_method("NucleoEventos", D_METHOD("mezcla", "x"), &NucleoEventos::mezcla);
	ClassDB::bind_method(D_METHOD("configurar_agendas", "tablas", "cfg"), &NucleoEventos::configurar_agendas);
	ClassDB::bind_method(D_METHOD("avanzar", "pm", "oc", "ind", "semilla", "rearmar", "rel", "economia"), &NucleoEventos::avanzar);
	ClassDB::bind_method(D_METHOD("elegir_agenda", "pm", "oc", "veces", "semilla", "ahora", "empuje", "umbral", "sep"), &NucleoEventos::elegir_agenda);
	ClassDB::bind_method(D_METHOD("configurar_ritmo", "cupo", "director"), &NucleoEventos::configurar_ritmo);
	ClassDB::bind_method(D_METHOD("cupo", "s", "ocurridos", "urgentes", "ahora"), &NucleoEventos::cupo);
	ClassDB::bind_method(D_METHOD("orden", "n"), &NucleoEventos::orden);
	ClassDB::bind_method(D_METHOD("en_rango", "dias", "ini", "fin"), &NucleoEventos::en_rango);
	ClassDB::bind_method(D_METHOD("vence", "pendientes", "ahora"), &NucleoEventos::vence);
}

NucleoEventos::NucleoEventos() {
	k_menor = String("menor");
	k_f = String("f");
	k_u = String("u");
	k_semana = String("semana");
	m_mapa = StringName("mapa");
	m_base = StringName("base");
	m_valores = StringName("valores");
	p_version = StringName("version");
}

int64_t NucleoEventos::version() const {
	return VERSION_EVENTOS;
}

// ------------------------------------------------------------------------------------------------ agendas del elenco

bool NucleoEventos::configurar_agendas(const Dictionary &t, const Dictionary &cfg) {
	// Copia las tablas que arma AgendasElenco._tablas (mismo orden) y las cifras de leyes.json › agendas_elenco que _avanzar lee.
	// Falso si falta algo: entonces las agendas siguen por GDScript.
	ag_listo = false;
	const char *claves[] = { "ev", "af", "tipo", "rel", "pid", "emp", "c_desde", "c_eco", "c_clave", "c_bajo", "c_alto", "c_mult", "crece" };
	for (const char *k : claves) {
		if (!t.has(k)) {
			return false;
		}
	}
	if (!cfg.has("tope_avance") || !cfg.has("avance_inicial_max") || !cfg.has("relacion")) {
		return false;
	}
	const PackedStringArray ev = t["ev"];
	const PackedFloat64Array af = t["af"];
	const PackedInt32Array tipo = t["tipo"];
	const PackedStringArray rel = t["rel"];
	const PackedStringArray pid = t["pid"];
	const PackedByteArray emp = t["emp"];
	const PackedInt32Array desde = t["c_desde"];
	const PackedByteArray eco = t["c_eco"];
	const PackedStringArray clave = t["c_clave"];
	const PackedFloat64Array bajo = t["c_bajo"];
	const PackedFloat64Array alto = t["c_alto"];
	const PackedFloat64Array mult = t["c_mult"];
	const int64_t n = ev.size();
	if (af.size() != n || tipo.size() != n || rel.size() != n || pid.size() != n || emp.size() != n || desde.size() < 1) {
		return false;
	}
	const int64_t nc = clave.size();
	if (eco.size() != nc || bajo.size() != nc || alto.size() != nc || mult.size() != nc || desde[desde.size() - 1] != nc) {
		return false;
	}
	const int64_t ntipos = desde.size() - 1;
	ag_ev.clear();
	ag_af.clear();
	ag_tipo.clear();
	ag_rel.clear();
	ag_pid.clear();
	ag_emp.clear();
	ag_mismo_pid.assign(n, std::vector<int>());
	for (int64_t i = 0; i < n; i++) {
		if (tipo[i] < 0 || tipo[i] >= ntipos) {
			return false;
		}
		ag_ev.push_back(Variant(ev[i]));
		ag_af.push_back(af[i]);
		ag_tipo.push_back(tipo[i]);
		ag_rel.push_back(Variant(rel[i]));
		ag_pid.push_back(Variant(pid[i]));
		ag_emp.push_back(emp[i]);
	}
	for (int64_t i = 0; i < n; i++) { // en el orden de las agendas, como _t_de_pid
		for (int64_t j = 0; j < n; j++) {
			if (pid[j] == pid[i]) {
				ag_mismo_pid[i].push_back((int)j);
			}
		}
	}
	c_desde.assign(desde.ptr(), desde.ptr() + desde.size());
	c_eco.assign(eco.ptr(), eco.ptr() + nc);
	c_clave.clear();
	for (int64_t j = 0; j < nc; j++) {
		c_clave.push_back(Variant(clave[j]));
	}
	c_slot.clear();
	s_eco.clear();
	s_clave.clear();
	for (int64_t j = 0; j < nc; j++) {
		int slot = -1;
		for (size_t q = 0; q < s_clave.size(); q++) {
			if (s_eco[q] == c_eco[j] && String(s_clave[q]) == clave[j]) {
				slot = (int)q;
				break;
			}
		}
		if (slot < 0) {
			slot = (int)s_clave.size();
			s_eco.push_back(c_eco[j]);
			s_clave.push_back(Variant(clave[j]));
		}
		c_slot.push_back(slot);
	}
	s_val.assign(s_clave.size(), 0.0);
	s_gen.assign(s_clave.size(), 0);
	c_bajo.assign(bajo.ptr(), bajo.ptr() + nc);
	c_alto.assign(alto.ptr(), alto.ptr() + nc);
	c_mult.assign(mult.ptr(), mult.ptr() + nc);
	ag_crece = (bool)t["crece"];
	ag_tope = (int64_t)cfg["tope_avance"];
	ag_ini_max = (int64_t)cfg["avance_inicial_max"] + 1;
	const Dictionary r = cfg["relacion"];
	if (!r.has("bajo") || !r.has("alto") || !r.has("mult_bajo") || !r.has("mult_alto")) {
		return false;
	}
	r_bajo = (double)r["bajo"];
	r_alto = (double)r["alto"];
	m_bajo = (double)r["mult_bajo"];
	m_alto = (double)r["mult_alto"];
	t_x.assign(ntipos, 0.0);
	t_gen.assign(ntipos, 0);
	vivas.clear();
	ag_val.assign(n, Variant());
	ag_rv.assign(n, 0.0);
	ag_rv_ver.assign(n, -1);
	ag_listo = true;
	return true;
}

void NucleoEventos::avanzar(const Dictionary &pm_c, const Dictionary &oc, const Dictionary &ind, int64_t semilla, bool rearmar, Object *rel_obj, Object *economia) {
	// = AgendasElenco._avanzar desde la lista de agendas vivas (las tablas ya están configuradas). `rearmar` = not is_same(_vivas_de, pm),
	// que GDScript también pide tras disparar o empujar una agenda: entonces se vuelve a leer el avance de cada agenda en pm (st["p"]).
	// Entre dos rearmados solo esta función escribe el avance de las agendas vivas, así que se lee de su espejo (ag_val) y no de pm.
	// Modifica pm en su lugar: es el mismo diccionario del estado.
	if (!ag_listo) {
		return;
	}
	Dictionary pm = pm_c;
	const int64_t tope = ag_tope;
	const int64_t n = (int64_t)ag_ev.size();
	if (rearmar) {
		vivas.clear();
		for (int64_t i = 0; i < n; i++) {
			if (ag_af[i] == 0.0) {
				continue; // las de «empuje» (avance 0) solo se mueven con empujar
			}
			ag_val[i] = pm.get(ag_ev[i], Variant());
			const int64_t v = ag_val[i].get_type() == Variant::NIL ? -1 : (int64_t)ag_val[i]; // int(pm.get(id, -1))
			if (!ag_crece || v < tope) {
				vivas.push_back((int)i);
			}
		}
	}
	if (vivas.empty()) {
		return;
	}
	gen += 1;
	const Dictionary rel = rel_obj->call(m_mapa); // una vez por semana, después de ver que hay agendas vivas (como en GDScript)
	const double rel_base = (double)rel_obj->call(m_base);
	const Variant ver_v = rel_obj->get(p_version); // sube cuando el mapa cambia (RelacionesActores.version)
	const int64_t ver = ver_v.get_type() == Variant::INT ? (int64_t)ver_v : -2; // sin versión: se lee cada vez
	Dictionary eco;
	bool hay_eco = false;
	int64_t llegan = 0;
	const int64_t pre = fnv32_mas_txt(fnv32_mas_int(FNV_BASE, semilla), ":agenda:"); // "%d:agenda:%s" % [semilla, id]
	for (int i : vivas) {
		const Variant &id = ag_ev[i];
		if (oc.has(id)) {
			continue;
		}
		const Variant &actual_v = ag_val[i];
		int64_t actual;
		if (actual_v.get_type() == Variant::NIL) { // punto de partida distinto por agenda y semilla
			actual = fnv32_mas(pre, (String)id) % ag_ini_max;
		} else {
			actual = (int64_t)actual_v;
		}
		const int k = ag_tipo[i];
		if (t_gen[k] != gen) {
			t_gen[k] = gen;
			double x0 = 1.0;
			for (int j = c_desde[k]; j < c_desde[k + 1]; j++) {
				const int q = c_slot[j];
				if (s_gen[q] != gen) { // = float((eco if económico else ind).get(clave, 0.0)): mismo diccionario, misma semana
					if (s_eco[q] == 1 && !hay_eco) {
						eco = economia->call(m_valores);
						hay_eco = true;
					}
					s_val[q] = (double)(s_eco[q] == 1 ? eco.get(s_clave[q], 0.0) : ind.get(s_clave[q], 0.0));
					s_gen[q] = gen;
				}
				const double v = s_val[q];
				if (v < c_bajo[j] || v > c_alto[j]) {
					x0 *= c_mult[j];
				}
			}
			t_x[k] = x0;
		}
		double x = t_x[k];
		if (ag_rv_ver[i] != ver || ver < 0) {
			ag_rv[i] = (double)rel.get(ag_rel[i], rel_base);
			ag_rv_ver[i] = ver;
		}
		const double rv = ag_rv[i];
		if (rv < r_bajo) {
			x *= m_bajo;
		} else if (rv > r_alto) {
			x *= m_alto;
		}
		const int64_t suma = actual + (int64_t)std::round(ag_af[i] * x); // roundi = Math::round (mitades lejos del cero)
		const int64_t nuevo = tope < suma ? tope : suma; // mini
		pm[id] = nuevo;
		ag_val[i] = nuevo;
		if (nuevo >= tope) {
			llegan += 1;
		}
	}
	if (llegan > 0 && ag_crece) { // las que llegaron al tope salen de la lista
		std::vector<int> quedan;
		quedan.reserve(vivas.size());
		for (int i : vivas) {
			const int64_t v = ag_val[i].get_type() == Variant::NIL ? -1 : (int64_t)ag_val[i];
			if (v < tope) {
				quedan.push_back(i);
			}
		}
		vivas.swap(quedan);
	}
}

static inline int64_t mezcla32(int64_t x) {
	// = Huella.mezcla32 (en GDScript el producto puede desbordar int64; los 32 bits bajos son los mismos sin signo)
	uint64_t u = (uint64_t)x;
	u = ((u ^ (u >> 16)) * 0x7FEB352DULL) & 0xFFFFFFFFULL;
	u = ((u ^ (u >> 15)) * 0x846CA68BULL) & 0xFFFFFFFFULL;
	return (int64_t)(u ^ (u >> 16));
}

int64_t NucleoEventos::elegir_agenda(const Dictionary &pm, const Dictionary &oc, const Dictionary &veces, int64_t semilla, int64_t ahora, bool empuje, int64_t umbral, int64_t sep) const {
	// = el recorrido de AgendasElenco.disparar: la agenda más madura (índice, o -1 si ninguna). El avance de las agendas que avanzan solas
	// sale del espejo de avanzar (GDScript solo llama aquí si el espejo está al día: is_same(_vivas_de, pm)); el de las de «empuje», de pm.
	if (!ag_listo) {
		return -1;
	}
	const int64_t n = (int64_t)ag_ev.size();
	int64_t mejor = -1, mejor_p = -1, mejor_n = 0, mejor_h = -1, pre = -1;
	for (int64_t i = 0; i < n; i++) {
		if (ag_emp[i] != (empuje ? 1 : 0)) {
			continue; // (la misma condición que en GDScript; aquí va primero porque no lee nada)
		}
		const Variant &id = ag_ev[i];
		int64_t p;
		if (ag_af[i] != 0.0) {
			p = ag_val[i].get_type() == Variant::NIL ? 0 : (int64_t)ag_val[i]; // int(pm.get(id, 0))
		} else {
			p = (int64_t)pm.get(id, 0);
		}
		if (p < umbral || p < mejor_p || oc.has(id)) {
			continue;
		}
		const int64_t nv = (int64_t)veces.get(ag_pid[i], 0);
		if (p == mejor_p && nv > mejor_n) {
			continue;
		}
		bool reciente = false; // = AgendasElenco._reciente(pid, ahora)
		for (int j : ag_mismo_pid[i]) {
			const Variant t = oc.get(ag_ev[j], Variant());
			if (t.get_type() != Variant::NIL && ahora - (int64_t)t < sep) {
				reciente = true;
				break;
			}
		}
		if (reciente) {
			continue;
		}
		if (p > mejor_p || nv < mejor_n) {
			mejor = i;
			mejor_p = p;
			mejor_n = nv;
			mejor_h = -1;
			continue;
		}
		if (pre < 0) {
			pre = fnv32_mas_txt(fnv32_mas_int(fnv32_mas_txt(fnv32_mas_int(FNV_BASE, semilla), ":"), ahora), ":"); // "%d:%d:" % [semilla, ahora]
		}
		if (mejor_h < 0) {
			mejor_h = mezcla32(fnv32_mas(pre, (String)ag_ev[mejor]));
		}
		const int64_t h = mezcla32(fnv32_mas(pre, (String)id));
		if (h > mejor_h) {
			mejor = i;
			mejor_h = h;
		}
	}
	return mejor;
}

int64_t NucleoEventos::mezcla(int64_t x) {
	return mezcla32(x);
}

// ------------------------------------------------------------------------------------------------ cupo compartido

bool NucleoEventos::configurar_ritmo(const Dictionary &c, const Dictionary &d) {
	// Cifras de leyes.json › director_eventos (d) y de su cupo_compartido (c) que lee RitmoEventos.cupo/_orden.
	rt_listo = false;
	const char *cc[] = { "fichas_tope", "fichas_semana", "fichas_piso", "prob_semana", "cuotas", "orden" };
	const char *cd[] = { "silencio_max", "prob_max", "ajuste_silencio", "silencio_libre" };
	for (const char *k : cc) {
		if (!c.has(k)) {
			return false;
		}
	}
	for (const char *k : cd) {
		if (!d.has(k)) {
			return false;
		}
	}
	fichas_tope = (double)c["fichas_tope"];
	fichas_semana = (double)c["fichas_semana"];
	fichas_piso = (double)c["fichas_piso"];
	prob_semana = (double)c["prob_semana"];
	silencio_max = (int64_t)d["silencio_max"];
	prob_max = (double)d["prob_max"];
	ajuste_silencio = (double)d["ajuste_silencio"];
	silencio_libre = (int64_t)d["silencio_libre"];
	if (!(prob_semana >= 0.0) || !(ajuste_silencio >= 0.0) || !(prob_max >= 0.0)) {
		return false; // cupo() usa los negativos como códigos
	}
	const Dictionary cu = c["cuotas"];
	const Array orden_c = c["orden"];
	fuentes.clear();
	cuota.clear();
	for (int64_t i = 0; i < orden_c.size(); i++) {
		fuentes.push_back(orden_c[i]);
		cuota.push_back((double)cu.get(orden_c[i], 0.0)); // una fuente sin cuota va al final
	}
	rt_listo = true;
	return true;
}

int64_t NucleoEventos::pantallas(const Array &evs, const Variant &k_menor) {
	// = RitmoEventos.pantallas: eventos de pantalla completa (los avisos «menores» no cuentan).
	int64_t n = 0;
	for (int64_t i = 0; i < evs.size(); i++) {
		const Dictionary e = evs[i];
		if (!e.get(k_menor, false).booleanize()) {
			n += 1;
		}
	}
	return n;
}

double NucleoEventos::cupo(const Dictionary &s_c, const Array &ocurridos, const Array &urgentes, int64_t ahora) {
	// = RitmoEventos.cupo desde las fichas hasta antes del sorteo (s = st(), ya validado en GDScript). Devuelve -1 si el cupo no se
	// abre, -2 si se abre sin sortear (silencio máximo) y, si hay que sortear, la probabilidad p (el cupo se abre si rng.randf() < p).
	Dictionary s = s_c;
	const double f = minf(fichas_tope, (double)s[k_f] + fichas_semana) - (double)pantallas(urgentes, k_menor);
	s[k_f] = maxf_(fichas_piso, f);
	if (pantallas(ocurridos, k_menor) > 0) {
		return -1.0;
	}
	const int64_t silencio = ahora - (int64_t)s[k_u];
	if (silencio >= silencio_max) {
		return -2.0;
	}
	if ((double)s[k_f] < 1.0) {
		return -1.0;
	}
	const int64_t extra = silencio - silencio_libre;
	return minf(prob_max, prob_semana + ajuste_silencio * (double)(extra > 0 ? extra : 0));
}

Array NucleoEventos::orden(const Dictionary &n) const {
	// = RitmoEventos._orden: fuentes de la más atrasada frente a su cuota a la menos (empates en el orden de los datos).
	double total = 1.0;
	const Array vals = n.values();
	for (int64_t i = 0; i < vals.size(); i++) {
		total += (double)vals[i];
	}
	const int nf = (int)fuentes.size();
	std::vector<double> atraso(nf);
	std::vector<int> idx(nf);
	for (int i = 0; i < nf; i++) {
		atraso[i] = cuota[i] * total - (double)n.get(fuentes[i], 0);
		idx[i] = i;
	}
	std::sort(idx.begin(), idx.end(), [&atraso](int a, int b) { return atraso[a] > atraso[b] || (atraso[a] == atraso[b] && a < b); });
	Array res;
	for (int i : idx) {
		res.push_back(fuentes[i]);
	}
	return res;
}

// ------------------------------------------------------------------------------------------------ programados y pendientes

PackedInt32Array NucleoEventos::en_rango(const PackedInt32Array &dias, int64_t ini, int64_t fin) const {
	// = el filtro de MotorEventos.procesar_semana: posiciones de los eventos programados con día dentro de la semana, en orden.
	PackedInt32Array res;
	const int32_t *p = dias.ptr();
	const int64_t n = dias.size();
	for (int64_t i = 0; i < n; i++) {
		if (!(p[i] < ini || p[i] > fin)) {
			res.push_back((int32_t)i);
		}
	}
	return res;
}

bool NucleoEventos::vence(const Array &pendientes, int64_t ahora) const {
	// = el primer recorrido de MotorEventos._cumplir_pendientes: ¿vence alguna consecuencia esta semana?
	for (int64_t i = 0; i < pendientes.size(); i++) {
		const Dictionary p = pendientes[i];
		if ((int64_t)p[k_semana] <= ahora) {
			return true;
		}
	}
	return false;
}
