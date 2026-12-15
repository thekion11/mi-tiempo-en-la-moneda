// Ruta nativa del mazo (MotorMazo.robar, refiltrar_mano y descartar_fin_semana). Los comentarios «=» marcan la función de GDScript
// que se replica; el orden de las operaciones sobre la mano, el mazo, el descarte y las anotaciones es el mismo (docs/NATIVO.md).
#include "nucleo_mazo.h"

#include <algorithm>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>

#include "aritmetica.h"

using namespace godot;
using namespace nucleo;

static const int64_t VERSION_MAZO = 3; // sube cada vez que cambia la interfaz o el cálculo (sim/nativo.gd la exige igual)
static const int64_t SIN_LIM = -(int64_t(1) << 62); // robar/refiltrar no fijaron MotorMazo._rec_lim (= sim/mazo_nativo.gd › SIN_LIM)

// Letras (char32, terminadas en 0) de un String sin pasar por la interfaz del motor: String de Godot es un único puntero (CowData)
// a sus datos, nulo si está vacío.
static inline const char32_t *letras(const String &s) {
	return *reinterpret_cast<const char32_t *const *>(s._native_ptr());
}

// = is_same(a, b) para diccionarios: Dictionary de Godot es un único puntero a sus datos compartidos.
static inline bool mismo(const Dictionary &a, const Dictionary &b) {
	return *reinterpret_cast<void *const *>(a._native_ptr()) == *reinterpret_cast<void *const *>(b._native_ptr());
}

static inline uint64_t hash_letras(const char32_t *p) {
	uint64_t h = 1469598103934665603ULL;
	if (p != nullptr) {
		for (; *p != 0; p++) {
			h = (h ^ (uint64_t)*p) * 1099511628211ULL;
		}
	}
	return h;
}

void NucleoMazo::_bind_methods() {
	ClassDB::bind_method(D_METHOD("version"), &NucleoMazo::version);
	ClassDB::bind_method(D_METHOD("configurar", "ix", "por_id", "lm", "sc", "crean"), &NucleoMazo::configurar);
	ClassDB::bind_method(D_METHOD("usar", "e", "por_id"), &NucleoMazo::usar);
	ClassDB::bind_method(D_METHOD("incorporar", "e", "cb", "ids"), &NucleoMazo::incorporar);
	ClassDB::bind_method(D_METHOD("por_hecho", "e", "cb", "ok"), &NucleoMazo::por_hecho);
	ClassDB::bind_method(D_METHOD("robar", "e", "cb", "n", "n_catalogo"), &NucleoMazo::robar);
	ClassDB::bind_method(D_METHOD("refiltrar", "e", "cb", "n_catalogo"), &NucleoMazo::refiltrar);
	ClassDB::bind_method(D_METHOD("descartar", "e"), &NucleoMazo::descartar);
	ClassDB::bind_method(D_METHOD("disponible", "e", "cb", "carta"), &NucleoMazo::disponible);
}

NucleoMazo::NucleoMazo() {
	sn_mano = StringName("mano");
	sn_mazo = StringName("mazo");
	sn_descarte = StringName("descarte");
	sn_ejec = StringName("cartas_ejecutadas");
	sn_extra = StringName("extra");
	sn_ind = StringName("indicadores");
	sn_eventos = StringName("eventos_ocurridos");
	sn_metas = StringName("metas_cumplidas");
	sn_gabinete = StringName("gabinete");
	sn_etapa = StringName("etapa");
	sn_turno = StringName("turno_actual");
	sn_dpt = StringName("dias_por_turno");
	sn_dias_carrera = StringName("dias_carrera");
	sn_semilla = StringName("semilla");
	sn_ciclo = StringName("ciclo");
	sn_circula = StringName("circula");
	sn_anio = StringName("anio");
	sn_disponible = StringName("disponible");
	sn_es_real = StringName("es_real");
	sn_reponer = StringName("reponer");
	sn_repetida = StringName("repetida");
	sn_gasto = StringName("gasto");
	sn_rng = StringName("rng");
	sn_pid = StringName("_pid");
	sn_randi_range = StringName("randi_range");
	k_id = String("id");
	k_mano_rec = String("mano_rec");
	k_sem = String("_sem");
	k_fiscal = String("fiscal");
	k_reales_en_mazo = String("reales_en_mazo");
	k_efectos = String("efectos");
	k_ind = String("ind");
	k_delta = String("delta");
	s_fiscal = String("fiscal");
	s_gobierno = String("gobierno");
	s_oposicion = String("oposicion");
	s_sem = String("_sem");
}

int64_t NucleoMazo::version() const {
	return VERSION_MAZO;
}

int NucleoMazo::buscar(const String &id) const {
	// = IndicesCartas.d_ix.get(id) (-1 si no está)
	const char32_t *p = letras(id);
	uint64_t i = hash_letras(p) & tmask;
	while (true) {
		int32_t s = tslot[i];
		if (s < 0) {
			return -1;
		}
		const std::u32string &t = tid[s];
		const char32_t *q = p != nullptr ? p : U"";
		size_t j = 0;
		while (j < t.size() && q[j] == t[j]) {
			j++;
		}
		if (j == t.size() && q[j] == 0) {
			return s; // tid se indexa por la posición v
		}
		i = (i + 1) & tmask;
	}
}

bool NucleoMazo::configurar(Object *ix, const Dictionary &p_por_id, const Dictionary &lm, const Dictionary &sc, const Dictionary &p_crean) {
	// Compila los índices del catálogo (IndicesCartas) y las secciones de leyes que lee MotorMazo._secciones. Falso si falta algo:
	// entonces se usa la ruta GDScript.
	listo = false;
	if (ix == nullptr || !lm.has("tamano")) {
		return false;
	}
	Dictionary d_ix = ix->get("d_ix");
	Array d_cartas = ix->get("d_cartas");
	PackedInt32Array d_k = ix->get("d_k");
	PackedInt32Array d_rara = ix->get("d_rara");
	PackedInt32Array k_cat = ix->get("k_cat");
	PackedInt32Array k_desde = ix->get("k_desde");
	PackedInt32Array k_hasta = ix->get("k_hasta");
	PackedByteArray d_marca = ix->get("d_marca");
	PackedStringArray d_ev = ix->get("d_ev");
	PackedFloat64Array d_fmin = ix->get("d_fmin");
	PackedStringArray d_meta = ix->get("d_meta");
	Array a_cats = ix->get("cats");
	Dictionary es_real = ix->get("es_real");
	int64_t n = d_cartas.size();
	if (d_k.size() != n || d_rara.size() != n || k_desde.size() != k_cat.size() || k_hasta.size() != k_cat.size()
			|| d_ev.size() != d_marca.size() || d_fmin.size() != d_marca.size() || d_meta.size() != d_marca.size()) {
		return false;
	}
	dcart.assign(n, Dictionary());
	dk.assign(n, 0);
	drara.assign(n, -1);
	esr.assign(n, 0);
	crea.assign(n, 0);
	gasto.assign(n, -1);
	idb.assign(n, std::string());
	tid.assign(n, std::u32string());
	const int32_t *pk = d_k.ptr();
	const int32_t *pr = d_rara.ptr();
	for (int64_t v = 0; v < n; v++) {
		dcart[v] = d_cartas[v];
		dk[v] = pk[v];
		drara[v] = pr[v];
		if (dk[v] < 0 || dk[v] >= k_cat.size() || drara[v] >= d_marca.size()) {
			return false;
		}
	}
	kcat.assign(k_cat.size(), 0);
	kdesde.assign(k_cat.size(), 0);
	khasta.assign(k_cat.size(), 0);
	for (int64_t k = 0; k < k_cat.size(); k++) {
		kcat[k] = k_cat[k];
		kdesde[k] = k_desde[k];
		khasta[k] = k_hasta[k];
		if (kcat[k] < 0 || kcat[k] >= a_cats.size()) {
			return false;
		}
	}
	dmarca.assign(d_marca.size(), 0);
	dev.assign(d_marca.size(), String());
	dmeta.assign(d_marca.size(), String());
	dfmin.assign(d_marca.size(), 0.0);
	for (int64_t r = 0; r < d_marca.size(); r++) {
		dmarca[r] = d_marca[r];
		dev[r] = d_ev[r];
		dmeta[r] = d_meta[r];
		dfmin[r] = d_fmin[r];
	}
	cats.assign(a_cats.size(), String());
	for (int64_t c = 0; c < a_cats.size(); c++) {
		cats[c] = a_cats[c];
	}
	uint64_t cap = 16;
	while (cap < (uint64_t)n * 2 + 2) {
		cap *= 2;
	}
	tmask = cap - 1;
	tslot.assign(cap, -1);
	Array claves = d_ix.keys();
	for (int64_t i = 0; i < claves.size(); i++) {
		Variant kv = claves[i];
		if (kv.get_type() != Variant::STRING) {
			return false;
		}
		String id = kv;
		int64_t v = d_ix[kv];
		if (v < 0 || v >= n || !tid[v].empty()) {
			return false;
		}
		const char32_t *p = letras(id);
		tid[v] = std::u32string(p != nullptr ? p : U"");
		if (tid[v].empty()) {
			return false;
		}
		uint64_t s = hash_letras(p) & tmask;
		while (tslot[s] >= 0) {
			s = (s + 1) & tmask;
		}
		tslot[s] = (int32_t)v;
	}
	Array er_k = es_real.keys(); // IndicesCartas.es_real y cartas_crean, por posición (con la tabla propia: sin hashear en el motor)
	Array er_v = es_real.values();
	for (int64_t i = 0; i < er_k.size(); i++) {
		int v = er_k[i].get_type() == Variant::STRING ? buscar(er_k[i]) : -1;
		if (v >= 0) {
			esr[v] = (bool)er_v[i] ? 1 : 0;
		}
	}
	Array cr_k = p_crean.keys();
	for (int64_t i = 0; i < cr_k.size(); i++) {
		int v = cr_k[i].get_type() == Variant::STRING ? buscar(cr_k[i]) : -1;
		if (v >= 0) {
			crea[v] = 1;
		}
	}
	pv.clear(); // cartas del catálogo por la identidad de su diccionario (dcart las mantiene vivas)
	pv.reserve(n * 2);
	for (int64_t v = 0; v < n; v++) {
		Variant idv = dcart[v].get(k_id, Variant());
		PorPuntero pp;
		pp.v = idv.get_type() == Variant::STRING ? buscar(idv) : -1;
		pp.propia = pp.v == v;
		pv[*reinterpret_cast<void *const *>(dcart[v]._native_ptr())] = pp;
	}
	por_id = p_por_id;
	ult_e = 0;
	crean = p_crean;
	lm_d = lm;
	configurar_reponer(ix);
	rec_k = (int64_t)lm.get("semanas_sin_repetir", 0); // = MotorMazo._secciones
	min_dis = (int64_t)lm.get("min_disenadas", 0);
	tamano = (int64_t)lm["tamano"];
	desc_k = (int64_t)lm.get("descartes_por_turno", 0);
	hay_sc = !sc.is_empty();
	sc_min = hay_sc ? (double)sc["costo_minimo"] : 0.0;
	sc_prob = hay_sc ? (double)sc["prob_omitir"] : 0.0;
	sc_umbral = hay_sc ? (double)sc["umbral"] : 0.0;
	co.assign(cats.size(), 0);
	km.assign(kcat.size(), 0);
	disp_inval = true;
	dturno = -1;
	ddpt = -1;
	danio = 0;
	listo = true;
	return true;
}

void NucleoMazo::de_motor(Ctx &c) {
	// Un núcleo configurado se comparte entre los motores con los mismos índices y leyes (sim/mazo_nativo.gd): si la llamada es de otro
	// estado, las cachés de disponibilidad se rehacen y las cartas por id son las de ese motor (MazoNativo._pid).
	uint64_t id = c.e->get_instance_id();
	if (id == ult_e) {
		return;
	}
	ult_e = id;
	disp_inval = true;
	dturno = -1;
	Variant p = c.cb->get(sn_pid);
	if (p.get_type() == Variant::DICTIONARY) {
		por_id = p;
	}
}

void NucleoMazo::usar(Object *e, const Dictionary &p_por_id) {
	// El motor de `e` usa ahora estas cartas por id (MotorTurno._cartas_por_id cambió): las cachés de disponibilidad se rehacen.
	ult_e = e != nullptr ? e->get_instance_id() : 0;
	por_id = p_por_id;
	disp_inval = true;
	dturno = -1;
}

void NucleoMazo::preparar(Ctx &c) {
	// = DisponibilidadMazo._preparar_disp: cachés por firma del gabinete, etapa y año de mandato.
	int64_t f = Array(c.e->get(sn_gabinete)).hash();
	String etapa = c.e->get(sn_etapa);
	if (disp_inval || f != dfirma || etapa != detapa) {
		disp_inval = false;
		dfirma = f;
		detapa = etapa;
		dopo = etapa == s_oposicion;
		std::fill(co.begin(), co.end(), 0);
		std::fill(km.begin(), km.end(), 0);
		dturno = -1;
	}
	int64_t turno = c.e->get(sn_turno);
	int64_t dpt = c.e->get(sn_dpt);
	if (turno != dturno || dpt != ddpt) {
		dturno = turno;
		ddpt = dpt;
		int64_t a = c.cb->call(sn_anio);
		if (a != danio) {
			danio = a;
			std::fill(km.begin(), km.end(), 0);
		}
	}
}

uint8_t NucleoMazo::clase(Ctx &c, int k) {
	// = DisponibilidadMazo._clase
	int ic = kcat[k];
	uint8_t b = co[ic];
	if (b == 0) {
		b = (bool)c.cb->call(sn_circula, cats[ic]) ? 2 : 1;
		co[ic] = b;
	}
	if (b == 2 && !dopo && (danio < kdesde[k] || danio > khasta[k])) {
		b = 1;
	}
	km[k] = b;
	return b;
}

bool NucleoMazo::rara(Ctx &c, int r) {
	// = DisponibilidadMazo._rara (evento, fiscal mínimo y meta)
	if (dopo) {
		return true;
	}
	if (!c.rara_lista) {
		c.rara_lista = true;
		c.eventos = c.e->get(sn_eventos);
		c.metas = c.e->get(sn_metas);
		c.fiscal = (double)Dictionary(c.e->get(sn_ind)).get(k_fiscal, 0.0);
	}
	uint8_t mk = dmarca[r];
	if ((mk & 1) != 0 && !c.eventos.has(dev[r])) {
		return false;
	}
	if ((mk & 2) != 0 && c.fiscal < dfmin[r]) {
		return false;
	}
	return (mk & 4) == 0 || c.metas.has(dmeta[r]);
}

bool NucleoMazo::disp_v(Ctx &c, int v) {
	int k = dk[v];
	uint8_t b = km[k];
	if (b == 0) {
		b = clase(c, k);
	}
	return b == 2 && (drara[v] < 0 || rara(c, drara[v]));
}

bool NucleoMazo::disp(Ctx &c, const Dictionary &carta) {
	// = DisponibilidadMazo._disp: una carta fuera del índice (o una copia) se revisa con MotorGabinete.disponible.
	Variant idv = carta.get(k_id, Variant());
	int v = idv.get_type() == Variant::STRING ? buscar(idv) : -1;
	if (v < 0 || !mismo(carta, dcart[v])) {
		return (bool)c.cb->call(sn_disponible, carta);
	}
	return disp_v(c, v);
}

const NucleoMazo::PorPuntero *NucleoMazo::de_carta(const Dictionary &carta) const {
	// Una carta del catálogo se reconoce por la identidad de su diccionario, sin leer su id ni buscarlo (null si no es del catálogo).
	auto it = pv.find(*reinterpret_cast<void *const *>(carta._native_ptr()));
	return it == pv.end() ? nullptr : &it->second;
}

bool NucleoMazo::es_real(Ctx &c, const Dictionary &carta) {
	// = MotorCartas.es_real (IndicesCartas.es_real por id; una carta suelta se revisa en GDScript)
	const PorPuntero *pp = de_carta(carta);
	if (pp != nullptr && pp->v >= 0) {
		return esr[pp->v] != 0;
	}
	Variant idv = carta.get(k_id, Variant());
	int v = idv.get_type() == Variant::STRING ? buscar(idv) : -1;
	if (v < 0) {
		return (bool)c.cb->call(sn_es_real, carta);
	}
	return esr[v] != 0;
}

int NucleoMazo::gasto_de(const Dictionary &carta) const {
	// = not (MotorLegal.costo_fiscal(carta["efectos"]) < _sc_min): la suma de los deltas negativos de «fiscal», sin escalar. -1 si la
	// carta tiene una forma que no se calcula aquí (entonces responde MazoNativo.gasto).
	Variant ev = carta.get(k_efectos, Variant());
	if (ev.get_type() != Variant::ARRAY) {
		return -1;
	}
	Array efs = ev;
	double costo = 0.0;
	for (int64_t i = 0; i < efs.size(); i++) {
		Variant efv = efs[i];
		if (efv.get_type() != Variant::DICTIONARY) {
			return -1;
		}
		Dictionary ef = efv;
		Variant ind = ef.get(k_ind, Variant());
		if (ind.get_type() != Variant::STRING) {
			return -1;
		}
		if (String(ind) != s_fiscal) {
			continue;
		}
		Variant dv = ef.get(k_delta, Variant());
		if (dv.get_type() != Variant::FLOAT && dv.get_type() != Variant::INT) {
			return -1;
		}
		double d = dv;
		if (d < 0.0) {
			costo -= d;
		}
	}
	return costo < sc_min ? 0 : 1;
}

bool NucleoMazo::omitir_caja(Ctx &c, const Dictionary &carta, const String &id, int v) {
	// = MotorMazo._omitir_caja: una carta de gasto se omite con prob_omitir, con un sorteo propio por carta y semana.
	bool es_gasto;
	if (v >= 0 && mismo(carta, dcart[v])) {
		if (gasto[v] < 0) {
			int g = gasto_de(carta);
			gasto[v] = (int8_t)(g >= 0 ? g : ((bool)c.cb->call(sn_gasto, carta) ? 1 : 0));
		}
		es_gasto = gasto[v] != 0;
	} else {
		es_gasto = (bool)c.cb->call(sn_gasto, carta);
	}
	if (!es_gasto) {
		return false;
	}
	if (!c.oc_lista) { // = Huella.fnv32("%d:%d:%d:" % [semilla, ciclo, turno])
		c.oc_lista = true;
		int64_t h = fnv32_mas_int(FNV_BASE, (int64_t)c.e->get(sn_semilla));
		h = fnv32_mas_txt(h, ":");
		h = fnv32_mas_int(h, (int64_t)c.e->get(sn_ciclo));
		h = fnv32_mas_txt(h, ":");
		h = fnv32_mas_int(h, (int64_t)c.e->get(sn_turno));
		c.oc_h = fnv32_mas_txt(h, ":");
	}
	int64_t h;
	if (v >= 0) {
		if (idb[v].empty()) { // bytes UTF-8 de «id:sin_caja», la primera vez que se sortea la carta
			CharString u = (String(tid[v].c_str()) + String(":sin_caja")).utf8();
			idb[v] = std::string(u.get_data(), u.length());
		}
		h = fnv32_mas_bytes(c.oc_h, idb[v].data(), (int64_t)idb[v].size());
	} else {
		h = fnv32_mas_txt(fnv32_mas(c.oc_h, id), ":sin_caja");
	}
	return (double)(h % 1000) / 1000.0 < sc_prob;
}

int64_t NucleoMazo::robar_interno(Ctx &c, int64_t n, int64_t n_catalogo) {
	// = MotorMazo._robar (con la disponibilidad ya preparada). Devuelve el valor de _rec_lim.
	Object *e = c.e;
	Array mano = e->get(sn_mano);
	Array mazo = e->get(sn_mazo);
	Array descarte = e->get(sn_descarte);
	int64_t intentos = mazo.size() + descarte.size() + n_catalogo;
	bool sin_caja = false;
	if (hay_sc && String(e->get(sn_etapa)) == s_gobierno) {
		sin_caja = (double)Dictionary(e->get(sn_ind)).get(k_fiscal, 0.0) < sc_umbral;
	}
	Variant rv = Dictionary(e->get(sn_extra)).get(k_mano_rec, Variant());
	Dictionary rec;
	bool hay_rec = false;
	int64_t lim = 0;
	if (rv.get_type() == Variant::DICTIONARY) {
		rec = rv;
		if (!rec.is_empty()) {
			lim = (int64_t)e->get(sn_dias_carrera) / (int64_t)e->get(sn_dpt) + (int64_t)e->get(sn_turno) - rec_k;
			hay_rec = (int64_t)rec.get(k_sem, -1) >= lim;
		}
	}
	Dictionary ej = e->get(sn_ejec);
	std::vector<String> aplazadas;
	bool rep_con_aplazadas = false;
	bool agotado = false;
	while (mano.size() < n && intentos > 0) {
		intentos -= 1;
		if (mazo.is_empty()) {
			if (rep_con_aplazadas || !reponer(c)) {
				agotado = !rep_con_aplazadas;
				break;
			}
			rep_con_aplazadas = !aplazadas.empty();
		}
		Variant idv = mazo.pop_back();
		if (ej.has(idv)) {
			continue;
		}
		String id = idv;
		Dictionary carta = por_id.get(idv, Variant());
		int v = buscar(id);
		bool ok = (v < 0 || !mismo(carta, dcart[v])) ? disp(c, carta) : disp_v(c, v);
		bool fuera = !ok;
		if (!fuera && (v >= 0 ? crea[v] != 0 : crean.has(idv)) && (bool)c.cb->call(sn_repetida, id)) {
			fuera = true;
		}
		if (!fuera && sin_caja && omitir_caja(c, carta, id, v)) {
			fuera = true;
		}
		if (fuera) {
			descarte.append(idv); // no disponible ahora: vuelve al descarte
			continue;
		}
		if (hay_rec && rec.has(idv) && (int64_t)rec.get(idv, 0) >= lim) {
			descarte.append(idv); // #154: recién descartada
			bool ya = false;
			for (const String &a : aplazadas) {
				if (a == id) {
					ya = true;
					break;
				}
			}
			if (!ya) {
				aplazadas.push_back(id);
			}
			continue;
		}
		mano.append(carta);
	}
	for (const String &id : aplazadas) {
		if (mano.size() >= n) {
			break;
		}
		descarte.erase(id);
		mazo.erase(id);
		mano.append(por_id.get(id, Variant()));
	}
	if (agotado) {
		return lim;
	}
	int64_t n_dis = 0;
	for (int64_t i = 0; i < mano.size(); i++) {
		if (!es_real(c, mano[i])) {
			n_dis += 1;
			if (n_dis >= min_dis) {
				return lim;
			}
		}
	}
	if (n_dis < min_dis) {
		completar(c, n_dis, min_dis);
	}
	return lim;
}

void NucleoMazo::completar(Ctx &c, int64_t n_dis, int64_t minimo) {
	// = MotorMazo._completar_disenadas: una carta real de la mano vuelve al fondo del mazo y entra una diseñada disponible.
	Array mano = c.e->get(sn_mano);
	Array mazo = c.e->get(sn_mazo);
	Dictionary ej = c.e->get(sn_ejec);
	while (n_dis < minimo) {
		int64_t ir = -1;
		for (int64_t j = mano.size() - 1; j >= 0; j--) {
			if (es_real(c, mano[j])) {
				ir = j;
				break;
			}
		}
		if (ir < 0) {
			return;
		}
		int64_t ia = -1;
		for (int64_t i = mazo.size() - 1; i >= 0; i--) {
			Variant idv = mazo[i];
			int v = buscar(idv);
			if ((v >= 0 && esr[v] != 0) || ej.has(idv)) {
				continue;
			}
			Dictionary cc = por_id.get(idv, Variant());
			if ((v < 0 && es_real(c, cc)) || !disp(c, cc)) {
				continue;
			}
			ia = i;
			break;
		}
		if (ia < 0) {
			return;
		}
		Dictionary real = mano[ir];
		mano[ir] = por_id.get(mazo[ia], Variant());
		mazo.remove_at(ia);
		mazo.insert(0, String(real.get(k_id, Variant())));
		n_dis += 1;
	}
}

int64_t NucleoMazo::robar(Object *e, Object *cb, int64_t n, int64_t n_catalogo) {
	// = MotorMazo.robar (tras _secciones). Devuelve el nuevo _rec_lim, o SIN_LIM si no cambia.
	Ctx c;
	c.e = e;
	c.cb = cb;
	de_motor(c);
	Array mano = e->get(sn_mano);
	if (mano.size() >= n) { // = _asegurar_disenadas_m
		int64_t n_dis = 0;
		for (int64_t i = 0; i < mano.size(); i++) {
			if (!es_real(c, mano[i])) {
				n_dis += 1;
				if (n_dis >= min_dis) {
					return SIN_LIM;
				}
			}
		}
		if (n_dis >= min_dis) {
			return SIN_LIM;
		}
		preparar(c);
		completar(c, n_dis, min_dis);
		return SIN_LIM;
	}
	preparar(c);
	return robar_interno(c, n, n_catalogo);
}

int64_t NucleoMazo::refiltrar(Object *e, Object *cb, int64_t n_catalogo) {
	// = MotorMazo.refiltrar_mano (tras _secciones): las cartas que dejaron de estar disponibles vuelven al descarte y entran otras.
	Ctx c;
	c.e = e;
	c.cb = cb;
	de_motor(c);
	preparar(c);
	Array mano = e->get(sn_mano);
	Array descarte = e->get(sn_descarte);
	Array quedan;
	bool cae = false;
	for (int64_t i = 0; i < mano.size(); i++) {
		Dictionary cc = mano[i];
		const PorPuntero *pp = de_carta(cc);
		bool ok;
		if (pp != nullptr && pp->propia) {
			ok = disp_v(c, pp->v);
		} else {
			Variant idv = cc.get(k_id, Variant());
			int v = idv.get_type() == Variant::STRING ? buscar(idv) : -1;
			ok = (v < 0 || !mismo(cc, dcart[v])) ? disp(c, cc) : disp_v(c, v);
		}
		if (ok) {
			if (cae) {
				quedan.append(cc);
			}
			continue;
		}
		if (!cae) {
			cae = true;
			quedan.set_typed(Variant::DICTIONARY, StringName(), Variant());
			for (int64_t j = 0; j < i; j++) {
				quedan.append(mano[j]);
			}
		}
		descarte.append(String(cc.get(k_id, Variant())));
	}
	if (cae) {
		e->set(sn_mano, quedan);
		mano = quedan;
	}
	if (mano.size() < tamano) {
		return robar_interno(c, tamano, n_catalogo);
	}
	int64_t n_dis = 0;
	for (int64_t i = 0; i < mano.size(); i++) {
		if (!es_real(c, mano[i])) {
			n_dis += 1;
			if (n_dis >= min_dis) {
				return SIN_LIM;
			}
		}
	}
	if (n_dis < min_dis) {
		completar(c, n_dis, min_dis);
	}
	return SIN_LIM;
}

void NucleoMazo::descartar(Object *e) {
	// = MotorMazo.descartar_fin_semana (tras _secciones): las cartas más antiguas sin jugar van al descarte, anotadas con su semana.
	Array mano = e->get(sn_mano);
	int64_t n = desc_k < mano.size() ? desc_k : mano.size();
	bool anotar = rec_k > 0;
	Dictionary extra = e->get(sn_extra);
	Dictionary rec;
	if (anotar) {
		Variant rv = extra.get(k_mano_rec, Dictionary());
		rec = rv;
	}
	int64_t sem = (int64_t)e->get(sn_dias_carrera) / (int64_t)e->get(sn_dpt) + (int64_t)e->get(sn_turno);
	if (anotar && !rec.is_empty()) {
		int64_t lim = sem + 1 - rec_k;
		Array claves = rec.keys();
		for (int64_t i = 0; i < claves.size(); i++) {
			Variant id = claves[i];
			if (id != Variant(s_sem) && (int64_t)rec.get(id, 0) < lim) {
				rec.erase(id);
			}
		}
	}
	Array descarte = e->get(sn_descarte);
	for (int64_t i = 0; i < n; i++) {
		Dictionary c = mano.pop_front();
		String id = c.get(k_id, Variant());
		descarte.append(id);
		if (anotar) {
			rec[id] = sem;
		}
	}
	if (anotar && n > 0) {
		rec[k_sem] = sem;
		extra[k_mano_rec] = rec;
	}
}

bool NucleoMazo::disponible(Object *e, Object *cb, const Dictionary &carta) {
	// = MotorMazo._preparar_disp + _disp(carta) (para la prueba de equivalencia, tests/test_nativo.gd)
	Ctx c;
	c.e = e;
	c.cb = cb;
	de_motor(c);
	preparar(c);
	return disp(c, carta);
}
