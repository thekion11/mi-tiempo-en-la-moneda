// Ruta nativa de la tendencia del día (TendenciaRedes.semana). Los comentarios «=» marcan la función de GDScript que se replica.
#include "nucleo_tendencia.h"

#include <godot_cpp/core/class_db.hpp>

#include "aritmetica.h"

using namespace godot;
using namespace nucleo;

static const int64_t VERSION_TENDENCIA = 2; // sube cada vez que cambia la interfaz o el cálculo (sim/nativo.gd la exige igual)

enum TipoTendencia { TT_TRASPIE, TT_CARTA_IMPOPULAR, TT_ESCANDALO, TT_RESPUESTA_FALLIDA, TT_LEY_APROBADA, TT_LEY_RECHAZADA,
	TT_OBRA_TERMINADA, TT_PROTESTA_REGIONAL, TT_INCIDENTE_EXTERIOR, TT_CRISIS, TT_BULO, TT_TEMA_LIBRE, TT_N };
static const char *NOMBRE_TT[TT_N] = { "traspie", "carta_impopular", "escandalo", "respuesta_fallida", "ley_aprobada", "ley_rechazada",
	"obra_terminada", "protesta_regional", "incidente_exterior", "crisis", "bulo", "tema_libre" };

enum AccionCandidata { A_RED_SOCIAL, A_VOCERIA, A_CARTA, A_ESCANDALO_MINISTRO, A_DECISION, A_VOTACION, A_OBRA_TERMINADA, A_VOZ_REGIONAL,
	A_EXTERIOR_INCIDENTE, A_EVENTO, A_N };
static const char *NOMBRE_A[A_N] = { "red_social", "voceria", "carta", "escandalo_ministro", "decision", "votacion", "obra_terminada",
	"voz_regional", "exterior_incidente", "evento" }; // = TendenciaRedes._CAND

void NucleoTendencia::_bind_methods() {
	ClassDB::bind_method(D_METHOD("version"), &NucleoTendencia::version);
	ClassDB::bind_method(D_METHOD("configurar", "cfg", "catalogo_leyes", "regiones"), &NucleoTendencia::configurar);
	ClassDB::bind_method(D_METHOD("semana", "s", "reg", "cur", "sem", "semilla", "apr", "imp", "catalogos"), &NucleoTendencia::semana);
	ClassDB::bind_method(D_METHOD("elegir_muro", "grupo", "f", "rec", "sem", "n", "autores", "gemelos", "azar"), &NucleoTendencia::elegir_muro);
}

NucleoTendencia::NucleoTendencia() {
	k_tipo = String("tipo");
	k_etapa = String("etapa");
	k_detalle = String("detalle");
	k_gobierno = String("gobierno");
	k_id = String("id");
	k_mal = String("mal");
	k_efectos = String("efectos");
	k_ind = String("ind");
	k_delta = String("delta");
	k_aprobacion = String("aprobacion");
	k_titulo = String("titulo");
	k_categoria = String("categoria");
	k_ministro = String("ministro");
	k_cartera = String("cartera");
	k_evento = String("evento");
	k_carta = String("carta");
	k_aprobada = String("aprobada");
	k_nombre = String("nombre");
	k_region = String("region");
	k_iso = String("iso");
	k_aplicado = String("aplicado");
	k_votacion = String("votacion");
	k_efectos_base = String("efectos_base");
	k_cohesion = String("cohesion");
	k_capital = String("capital");
	k_ref = String("ref");
	k_cat = String("cat");
	k_reg = String("reg");
	k_h = String("h");
	k_a = String("a");
	k_s = String("s");
	k_cur = String("cur");
	k_t = String("t");
	k_r = String("r");
	s_vacio = String("");
}

int64_t NucleoTendencia::version() const {
	return VERSION_TENDENCIA;
}

double NucleoTendencia::num(const Variant &v) {
	return (double)v;
}

bool NucleoTendencia::configurar(const Dictionary &c, const Dictionary &leyes, const Array &regiones) {
	// = las lecturas de cfg(), de leyes.json › prensa › umbral_evento y de TendenciaRedes._region, hechas una vez. Falso si falta algo:
	// entonces se usa la ruta GDScript.
	Dictionary tipos = c.get("tipos", Dictionary());
	peso_tt.clear();
	for (int t = 0; t < TT_N; t++) {
		String nom = NOMBRE_TT[t];
		if (!tipos.has(nom)) {
			return false;
		}
		Dictionary d = tipos[nom];
		peso_tt.push_back(num(d["peso"]));
	}
	codigo_accion = Dictionary();
	for (int a = 0; a < A_N; a++) {
		codigo_accion[String(NOMBRE_A[a])] = (int64_t)a;
	}
	Dictionary prensa = leyes.get("prensa", Dictionary());
	if (!prensa.has("umbral_evento") || !c.has("prob_bulo")) {
		return false;
	}
	umbral_evento = num(prensa["umbral_evento"]);
	prob_bulo = num(c["prob_bulo"]);
	nombre_region = Dictionary();
	for (int64_t i = 0; i < regiones.size(); i++) {
		Dictionary r = regiones[i];
		String id = r["id"];
		if (!nombre_region.has(id)) {
			nombre_region[id] = String(r["nombre"]);
		}
	}
	listo = true;
	return true;
}

bool NucleoTendencia::impopular(const Dictionary &cartas, const Variant &cid, double &suma) const {
	// = TendenciaRedes._impopular: ¿los efectos de la carta restan aprobación?
	suma = 0.0;
	Dictionary cc = cartas.get(cid, Dictionary());
	Array efs = cc.get(k_efectos, Array());
	for (int64_t i = 0; i < efs.size(); i++) {
		const Dictionary ef = efs[i];
		if (String(ef.get(k_ind, s_vacio)) == String(k_aprobacion)) {
			suma += num(ef[k_delta]);
		}
	}
	return suma < 0.0;
}

bool NucleoTendencia::es_crisis(const Dictionary &evt) const {
	// = HechosPrensa._tipo_evento(evt, umbral) == "crisis"
	double suma = 0.0;
	Array efs = evt.get(k_efectos_base, Array());
	for (int64_t i = 0; i < efs.size(); i++) {
		Dictionary ef = efs[i];
		Variant ind = String(ef.get(k_ind, s_vacio));
		if (ind == k_aprobacion || ind == k_cohesion || ind == k_capital) {
			suma += num(ef.get(k_delta, 0.0));
		}
	}
	return suma <= -umbral_evento;
}

bool NucleoTendencia::candidato(int cod, const Dictionary &d, const Array &catalogos, Candidato &c) const {
	// = TendenciaRedes._candidato (catalogos = [cartas por id, ministros, eventos por id, países por código])
	const Dictionary nada;
	switch (cod) {
		case A_RED_SOCIAL:
		case A_VOCERIA:
			if (!(bool)d.get(k_mal, false)) {
				return false;
			}
			c.tipo = TT_TRASPIE;
			c.ref = cod == A_RED_SOCIAL ? "@traspie_redes" : "@traspie_voceria";
			return true;
		case A_CARTA: {
			const Dictionary cartas = catalogos[0];
			Dictionary cc = cartas.get(String(d[k_id]), nada);
			double suma = 0.0;
			if (!impopular(cartas, String(d[k_id]), suma)) {
				return false;
			}
			c.tipo = TT_CARTA_IMPOPULAR;
			c.ref = String(cc[k_titulo]);
			c.extra = 0;
			c.valor_extra = String(cc.get(k_categoria, s_vacio));
			return true;
		}
		case A_ESCANDALO_MINISTRO: {
			const Dictionary ministros = catalogos[1];
			Dictionary mi = ministros.get(String(d[k_ministro]), nada);
			c.tipo = TT_ESCANDALO;
			c.ref = String(mi.get(k_cartera, s_vacio));
			return true;
		}
		case A_DECISION:
			if ((bool)d.get(k_mal, false)) {
				const Dictionary eventos = catalogos[2];
				Dictionary evt = eventos.get(String(d[k_evento]), nada);
				c.tipo = TT_RESPUESTA_FALLIDA;
				c.ref = String(evt.get(k_titulo, s_vacio));
				return true;
			}
			return false;
		case A_VOTACION: {
			const Dictionary cartas = catalogos[0];
			Dictionary cv = cartas.get(String(d[k_carta]), nada);
			if (cv.is_empty()) {
				return false;
			}
			c.tipo = (bool)d[k_aprobada] ? TT_LEY_APROBADA : TT_LEY_RECHAZADA;
			c.ref = String(cv.get(k_titulo, s_vacio));
			return true;
		}
		case A_OBRA_TERMINADA:
			c.tipo = TT_OBRA_TERMINADA;
			c.ref = String(d.get(k_nombre, s_vacio));
			return true;
		case A_VOZ_REGIONAL: {
			String t = d.get(k_tipo, s_vacio);
			if (t == "protesta" || t == "crisis") {
				String id = d[k_region];
				c.tipo = TT_PROTESTA_REGIONAL;
				c.ref = String(nombre_region.get(id, id)); // = _region(): el nombre, o el id si no está en el catálogo
				c.extra = 2;
				c.valor_extra = id;
				return true;
			}
			return false;
		}
		case A_EXTERIOR_INCIDENTE: {
			const Dictionary paises = catalogos[3];
			String iso = d[k_iso];
			Dictionary p = paises.get(iso, nada);
			c.tipo = TT_INCIDENTE_EXTERIOR;
			c.ref = String(p.get(k_nombre, s_vacio));
			c.extra = 1;
			c.valor_extra = iso;
			return true;
		}
		case A_EVENTO:
			if ((bool)d.get(k_aplicado, true)) {
				const Dictionary eventos = catalogos[2];
				Dictionary evt = eventos.get(String(d[k_id]), nada);
				if (!evt.is_empty() && evt.get(k_votacion, Variant()).get_type() == Variant::NIL && es_crisis(evt)) {
					c.tipo = TT_CRISIS;
					c.ref = String(evt.get(k_titulo, s_vacio));
					return true;
				}
			}
			return false;
	}
	return false;
}

void NucleoTendencia::semana(const Dictionary &s_c, const Array &reg, int64_t cur, int64_t sem, int64_t semilla, double apr,
		const Dictionary &imp_c, const Array &catalogos) {
	// = TendenciaRedes.semana desde el recorrido del registro (GDScript ya creó el estado, comprobó la semana y ajustó el cursor `cur`).
	ERR_FAIL_COND(!listo);
	Dictionary s = s_c;
	Dictionary imp = imp_c; // caché carta -> ¿resta aprobación? (la de GDScript: no es estado)
	const Dictionary cartas = catalogos[0];
	Candidato mejor;
	bool hay = false;
	double peso = 0.0;
	const double p_imp = peso_tt[TT_CARTA_IMPOPULAR];
	int64_t n = reg.size();
	for (int64_t i = cur; i < n; i++) {
		const Dictionary a = reg[i];
		const int64_t cod = (int64_t)codigo_accion.get(a[k_tipo], -1);
		if (cod < 0 || a[k_etapa] != k_gobierno) {
			continue;
		}
		const Dictionary d = a[k_detalle];
		if (cod == A_CARTA) { // solo se arma el candidato si la carta resta aprobación y ganaría
			const Variant cid = String(d[k_id]);
			Variant iv = imp.get(cid, Variant());
			if (iv.get_type() == Variant::NIL) {
				double suma = 0.0;
				iv = impopular(cartas, cid, suma);
				imp[cid] = iv;
			}
			if (!(bool)iv || p_imp < peso) {
				continue;
			}
		}
		Candidato c;
		if (candidato((int)cod, d, catalogos, c) && !c.ref.is_empty() && peso_tt[(size_t)c.tipo] >= peso) {
			peso = peso_tt[(size_t)c.tipo];
			mejor = c;
			hay = true;
		}
	}
	int64_t h = fnv32_mas_int(FNV_BASE, semilla); // = Huella.fnv32("%d:%d:tendencia" % [semilla, sem])
	h = fnv32_mas_txt(h, ":");
	h = fnv32_mas_int(h, sem);
	h = fnv32_mas_txt(h, ":tendencia");
	Dictionary t;
	if (!hay) {
		t[k_tipo] = String((double)(h % 10000) / 10000.0 < prob_bulo ? "bulo" : "tema_libre");
		t[k_ref] = s_vacio;
	} else {
		t[k_tipo] = String(NOMBRE_TT[mejor.tipo]);
		t[k_ref] = mejor.ref;
		if (mejor.extra >= 0) {
			t[mejor.extra == 0 ? k_cat : (mejor.extra == 1 ? k_iso : k_reg)] = mejor.valor_extra;
		}
	}
	const Variant *extras[3] = { &k_cat, &k_iso, &k_reg }; // = for k in ["cat", "iso", "reg"]: if not mejor.has(k): mejor[k] = ""
	for (int k = 0; k < 3; k++) {
		if (!(hay && mejor.extra == k)) {
			t[*extras[k]] = s_vacio;
		}
	}
	t[k_h] = h;
	t[k_a] = apr;
	s[k_s] = sem;
	s[k_cur] = n;
	s[k_t] = t;
	s[k_r] = s_vacio;
}


Variant NucleoTendencia::elegir_muro(const Array &grupo, const Dictionary &f, const Dictionary &rec, int64_t sem, int64_t n, const Array &autores,
		const Array &gemelos, Object *azar) const {
	// = MotorRedes._elegir desde el recorrido del grupo de plantillas compiladas (GDScript ya sembró `azar` y armó el grupo). Cada entrada:
	// [plantilla, id, ind, bajo|NAN, alto|NAN, pide, posiciones de autores] (MotorRedes.C_*). Devuelve [[plantilla, autor], …], o null si
	// se acabaron las frescas y habría que ordenar las viejas por semana (casi nunca): entonces GDScript lo hace todo de nuevo.
	RandomNumberGenerator *rng = Object::cast_to<RandomNumberGenerator>(azar);
	if (rng == nullptr) {
		return Variant();
	}
	Array candidatas;
	int64_t viejas = 0;
	for (int64_t i = 0; i < grupo.size(); i++) {
		const Array c = grupo[i];
		const String ind = c[2];
		if (!ind.is_empty()) {
			const double x = (double)f.get(ind, 0.0);
			if (x >= (double)c[3] || x <= (double)c[4]) { // NAN: sin ese tope (toda comparación con NAN es falsa)
				continue;
			}
		}
		const Variant id = c[1];
		if (rec.has(id) && (int64_t)rec[id] != sem) {
			viejas++;
		} else {
			candidatas.push_back(c);
		}
	}
	const int64_t na = autores.size();
	PackedByteArray usado;
	usado.resize(na);
	usado.fill(0);
	Array res;
	while (res.size() < n && !(candidatas.is_empty() && viejas == 0)) {
		if (candidatas.is_empty()) {
			return Variant(); // las viejas se ordenan por semana en GDScript
		}
		const int64_t k = rng->randi_range(0, (int32_t)(candidatas.size() - 1));
		const Array c = candidatas[k];
		candidatas.remove_at(k);
		const PackedInt32Array aut = c[6];
		PackedInt32Array del_tipo; // los que pueden firmarla y no firmaron esta semana, en el orden del catálogo
		for (int64_t j = 0; j < aut.size(); j++) {
			if (usado[aut[j]] == 0) {
				del_tipo.push_back(aut[j]);
			}
		}
		if (del_tipo.is_empty()) {
			continue;
		}
		int32_t i_a = del_tipo[rng->randi_range(0, (int32_t)(del_tipo.size() - 1))];
		Array par;
		par.push_back(c[0]);
		par.push_back(autores[i_a]);
		res.push_back(par);
		const PackedInt32Array gem = gemelos[i_a]; // = Array.erase: sale el primero igual que quede
		for (int64_t j = 0; j < gem.size(); j++) {
			if (usado[gem[j]] == 0) {
				i_a = gem[j];
				break;
			}
		}
		usado.set(i_a, 1);
	}
	return res;
}
