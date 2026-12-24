// Ruta nativa de la profundidad de personajes. Los comentarios «=» marcan la función de GDScript que se replica, operación por operación.
#include "nucleo_personajes.h"

#include <cmath>

#include <godot_cpp/core/class_db.hpp>

#include "aritmetica.h"

using namespace godot;
using namespace nucleo;

static const int64_t VERSION_PERSONAJES = 2; // sube cada vez que cambia la interfaz o el cálculo (sim/nativo.gd la exige igual)

enum Accion { A_CARTA, A_DELEGACION_ANULADA, A_ESCANDALO_MINISTRO, A_PRESUPUESTO_INCIDENTE, A_VOTACION, A_VETO, A_CONSULTA,
	A_PRESUPUESTO_ASIGNADO, A_RENUNCIA, A_REMOCION_MINISTRO, A_ASESOR_DESPEDIDO, A_N };
static const char *NOMBRE_A[A_N] = { "carta", "delegacion_anulada", "escandalo_ministro", "presupuesto_incidente", "votacion", "veto",
	"consulta", "presupuesto_asignado", "renuncia", "remocion_ministro", "asesor_despedido" }; // = HechosPersonajes.RELEVANTES

void NucleoPersonajes::_bind_methods() {
	ClassDB::bind_method(D_METHOD("version"), &NucleoPersonajes::version);
	ClassDB::bind_method(D_METHOD("configurar", "cfg", "agendas", "ampliado", "titulos_mocion"), &NucleoPersonajes::configurar);
	ClassDB::bind_method(D_METHOD("reiniciar"), &NucleoPersonajes::reiniciar);
	ClassDB::bind_method(D_METHOD("pase", "todos", "elenco", "k", "par", "crisis", "sin_caja", "acum", "sem", "cartas", "prof"), &NucleoPersonajes::pase);
	ClassDB::bind_method(D_METHOD("leer", "mt", "reg", "todos", "tocados", "sem", "gabinete", "ministros", "cartas", "prof", "gab", "arcos"),
			&NucleoPersonajes::leer);
	ClassDB::bind_method(D_METHOD("animos", "todos", "ids", "crisis", "sin_caja", "prof"), &NucleoPersonajes::animos);
	ClassDB::bind_method(D_METHOD("buscar", "todos", "elenco", "gabinete", "vividos", "grupos", "ministros", "semilla", "sem"), &NucleoPersonajes::buscar);
	ClassDB::bind_method(D_METHOD("sorteo", "semilla", "sem", "tipo", "id"), &NucleoPersonajes::sorteo);
}

NucleoPersonajes::NucleoPersonajes() {
	k_tipo = String("tipo");
	k_etapa = String("etapa");
	k_detalle = String("detalle");
	k_gobierno = String("gobierno");
	k_delegada = String("delegada");
	k_id = String("id");
	k_ministro = String("ministro");
	k_cartera = String("cartera");
	k_slot = String("slot");
	k_carta = String("carta");
	k_aprobada = String("aprobada");
	k_resultado = String("resultado");
	k_mocion = String("mocion");
	k_opcion = String("opcion");
	k_sale = String("sale");
	k_categoria = String("categoria");
	k_titulo = String("titulo");
	k_cursor = String("cursor");
	k_acum = String("acum");
	k_lealtad = String("lealtad");
	k_relacion = String("relacion");
	k_ambicion = String("ambicion");
	k_competencia = String("competencia");
	k_humor = String("humor");
	k_exitos = String("exitos");
	k_rasgo = String("rasgo");
	k_arco = String("arco");
	k_animo = String("animo");
	k_memoria = String("memoria");
	k_semana = String("semana");
	k_ref = String("ref");
	k_fuera = String("fuera");
	k_ministerio = String("ministerio");
	k_esc = String("esc");
	k_herida = String("herida");
	k_riesgo = String("riesgo_escandalo");
	s_ascenso = String("ascenso");
	s_reconciliacion = String("reconciliacion");
	s_ambicioso = String("ambicioso");
	s_vacio = String("");
	s_traicion = String("traicion");
	s_escandalo = String("escandalo");
	s_renuncia = String("renuncia");
	s_molesto = String("molesto");
	s_preocupado = String("preocupado");
	s_contento = String("contento");
	s_neutral = String("neutral");
	s_presupuesto_extra = String("el presupuesto extra");
	s_vetada = String("vetada");
	s_insistida = String("insistida");
	s_promulgada = String("promulgada");
	s_aprobar = String("aprobar");
	s_presupuesto = String("presupuesto");
	s_posponer = String("posponer");
	m_estado_de = StringName("estado_de");
	m_salida = StringName("salida");
	m_marcar_escandalo = StringName("marcar_escandalo");
	m_titular = StringName("titular");
	m_es_hacienda = StringName("es_hacienda");
	t_carta = t_delegacion = t_delegacion_fallida = t_escandalo = t_ley_aprobada = t_ley_rechazada = t_veto = t_promulgo = -1;
	t_presupuesto = t_agenda_a_favor = t_agenda_en_contra = t_consejo_aceptado = t_consejo_ignorado = -1;
}

int64_t NucleoPersonajes::version() const {
	return VERSION_PERSONAJES;
}

int NucleoPersonajes::tipo_de(const Variant &t) {
	// Código de un tipo de hecho; uno que no está en la sección queda registrado sin efecto (= _vector vacío).
	Variant c = cod_tipo.get(t, Variant());
	if (c.get_type() != Variant::NIL) {
		return (int)(int64_t)c;
	}
	int n = (int)nom_tipo.size();
	cod_tipo[String(t)] = (int64_t)n;
	nom_tipo.push_back(String(t));
	for (auto &por : vec) {
		por.push_back(Vec());
	}
	acumulado.push_back(false);
	grupo.push_back(std::vector<Miembro>());
	return n;
}

int NucleoPersonajes::rasgo_de(const Variant &r) const {
	Variant c = cod_rasgo.get(r, Variant());
	return c.get_type() == Variant::NIL ? (int)vec.size() - 1 : (int)(int64_t)c;
}

void NucleoPersonajes::reiniciar() {
	// El núcleo configurado pasa a otro motor (sim/personajes_nativo.gd lo comparte entre motores con la misma configuración): se
	// olvidan los titulares por gabinete y quién es de hacienda, que se volvieron a preguntar a ese motor.
	gab_tit = Array();
	tit = Dictionary();
	hacienda = Dictionary();
}

bool NucleoPersonajes::configurar(const Dictionary &cfg, const Dictionary &p_agendas, const Array &ampliado, const Dictionary &p_titulos) {
	// = ProfundidadPersonajes.cfg(), _vector, acumulados() y HechosPersonajes._grupos / _veto, hechos una vez. Falso si falta algo:
	// entonces se usa la ruta GDScript.
	listo = false;
	const char *secciones[] = { "hechos", "rasgos", "deriva", "animo", "memoria", "grupos", "mociones" };
	for (const char *s : secciones) {
		if (!cfg.has(s) || cfg[s].get_type() != Variant::DICTIONARY) {
			return false;
		}
	}
	Dictionary h = cfg["hechos"];
	Dictionary r = cfg["rasgos"];
	Dictionary dv = cfg["deriva"];
	Dictionary an = cfg["animo"];
	Dictionary mc = cfg["memoria"];
	Dictionary g = cfg["grupos"];
	if (!dv.has("humor_max") || !an.has("molesto_humor") || !an.has("molesto_relacion") || !an.has("contento_humor") ||
			!an.has("contento_relacion") || !mc.has("max") || !mc.has("olvido_semanas") || !mc.has("menores")) {
		return false;
	}
	cod_tipo = Dictionary();
	nom_tipo.clear();
	cod_rasgo = Dictionary();
	vec.clear();
	humor_rasgo.clear();
	acumulado.clear();
	grupo.clear();
	Array rk = r.keys();
	for (int64_t i = 0; i < rk.size(); i++) {
		cod_rasgo[rk[i]] = i;
	}
	vec.resize(rk.size() + 1); // + rasgo desconocido
	Array hk = h.keys();
	for (int64_t i = 0; i < hk.size(); i++) {
		tipo_de(hk[i]);
	}
	const char *literales[] = { "carta", "delegacion", "delegacion_fallida", "escandalo", "ley_aprobada", "ley_rechazada", "veto", "promulgo",
		"presupuesto", "agenda_a_favor", "agenda_en_contra", "consejo_aceptado", "consejo_ignorado" };
	int *codigos[] = { &t_carta, &t_delegacion, &t_delegacion_fallida, &t_escandalo, &t_ley_aprobada, &t_ley_rechazada, &t_veto, &t_promulgo,
		&t_presupuesto, &t_agenda_a_favor, &t_agenda_en_contra, &t_consejo_aceptado, &t_consejo_ignorado };
	for (int i = 0; i < 13; i++) {
		*codigos[i] = tipo_de(String(literales[i]));
	}
	Array ac = cfg.get("acumulados", Array());
	for (int64_t i = 0; i < ac.size(); i++) {
		acumulado[tipo_de(ac[i])] = true;
	}
	const Dictionary nada;
	const char *claves[4] = { "lealtad", "relacion", "ambicion", "competencia" }; // = ProfundidadPersonajes.CLAVES
	for (int ri = 0; ri < (int)vec.size(); ri++) {
		Dictionary rr = ri < rk.size() ? (Dictionary)r[rk[ri]] : nada;
		humor_rasgo.push_back((double)rr.get("humor", 1.0));
		for (int t = 0; t < (int)nom_tipo.size(); t++) {
			Dictionary ht = h.get(nom_tipo[t], nada);
			Vec v;
			if (!ht.is_empty()) { // = _vector(rasgo, tipo)
				v.valido = true;
				for (int k = 0; k < 4; k++) {
					double dl = (double)ht.get(claves[k], 0.0);
					v.v[k] = dl * (double)rr.get(dl >= 0.0 ? "pos" : "neg", 1.0);
				}
				v.v[4] = (double)ht.get("humor", 0.0) * (double)rr.get("humor", 1.0);
				v.v[5] = (double)ht.get("exito", 0.0);
			}
			vec[ri][t] = v;
		}
	}
	for (int t = 0; t < (int)nom_tipo.size(); t++) { // = HechosPersonajes._grupos (lista por hecho de grupo)
		for (int64_t i = 0; i < ampliado.size(); i++) {
			Dictionary pj = ampliado[i];
			double dl = (double)((Dictionary)g.get(String(pj.get("grupo", "")), nada)).get(nom_tipo[t], 0.0);
			if (dl != 0.0) {
				Miembro m;
				m.id = String(pj["id"]);
				m.dl = dl;
				grupo[t].push_back(m);
			}
		}
	}
	menores = Dictionary();
	Array me = mc["menores"];
	for (int64_t i = 0; i < me.size(); i++) {
		menores[me[i]] = true;
	}
	an_mh = (double)an["molesto_humor"];
	an_mr = (double)an["molesto_relacion"];
	an_ch = (double)an["contento_humor"];
	an_cr = (double)an["contento_relacion"];
	hmax = (double)dv["humor_max"];
	mem_max = (int64_t)mc["max"];
	mem_olvido = (int64_t)mc["olvido_semanas"];
	hay_agendas = !p_agendas.is_empty();
	cod_pid = Dictionary();
	pids.clear();
	pos_acc.clear();
	cod_agenda = Dictionary();
	puntos.clear();
	Array gk = p_agendas.keys();
	for (int64_t i = 0; i < gk.size(); i++) {
		Array filas = p_agendas[gk[i]];
		std::vector<Punto> l;
		for (int64_t j = 0; j < filas.size(); j++) {
			Array par = filas[j];
			Punto p;
			p.pid = pid_de(String(par[0]));
			p.tipo = (int64_t)par[1] > 0 ? t_agenda_a_favor : t_agenda_en_contra;
			l.push_back(p);
		}
		cod_agenda[gk[i]] = (int64_t)puntos.size();
		puntos.push_back(l);
	}
	mociones = cfg["mociones"];
	titulos_mocion = p_titulos;
	cod_accion = Dictionary();
	for (int a = 0; a < A_N; a++) {
		cod_accion[String(NOMBRE_A[a])] = (int64_t)a;
	}
	gab_tit = Array();
	tit = Dictionary();
	hacienda = Dictionary();
	arcos_listos = false;
	Dictionary ar = cfg.get("arcos", Dictionary());
	const char *arcos_req[] = { "renuncia", "traicion", "reconciliacion", "ascenso", "escandalo" };
	bool hay_arcos = true;
	for (const char *a : arcos_req) {
		hay_arcos = hay_arcos && ar.get(a, Variant()).get_type() == Variant::DICTIONARY;
	}
	if (hay_arcos) { // = las lecturas de ArcosPersonajes._buscar, una vez
		Dictionary ren = ar["renuncia"], tra = ar["traicion"], rec = ar["reconciliacion"], asc = ar["ascenso"], esc = ar["escandalo"];
		arc.ren_leal = ren["lealtad_max"];
		arc.ren_rel = ren["relacion_max"];
		arc.tra_leal = tra["lealtad_max"];
		arc.tra_amb = tra["ambicion_min"];
		arc.tra_prob = tra["prob"];
		arc.tra_mult = tra["mult_rasgo"];
		arc.tra_excluidos = tra["grupos_excluidos"];
		arc.rec_rel = rec["relacion_min"];
		arc.rec_leal = rec["lealtad_min"];
		arc.asc_comp = asc["competencia_min"];
		arc.asc_leal = asc["lealtad_min"];
		arc.asc_amb = asc["ambicion_min"];
		arc.asc_rebaja = asc["rebaja_ambicioso"];
		arc.asc_exitos = asc["exitos_min"];
		arc.asc_prob = asc["prob"];
		arc.esc_base = esc["prob_base"];
		arc.esc_riesgo = esc["prob_por_riesgo"];
		arc.esc_mult = esc["mult_rasgo"];
		arcos_listos = true;
	}
	listo = true;
	return true;
}

double NucleoPersonajes::azar(int64_t semilla, int64_t sem, int64_t tipo, const String &id) {
	// = ArcosPersonajes._azar: mezcla entera de la semilla, la semana, el tipo y Huella.fnv32(id). Los productos se hacen sin signo:
	// GDScript los hace en int64 y se desbordan igual (mismos 64 bits), y solo quedan los 32 bits bajos.
	uint64_t h = (uint64_t)fnv32_mas(FNV_BASE, id);
	uint64_t x = (h ^ ((uint64_t)semilla * 0x9E3779B1ULL) ^ ((uint64_t)sem * 0x85EBCA6BULL) ^ ((uint64_t)tipo * 0xC2B2AE35ULL)) & 0xFFFFFFFFULL;
	x = ((x ^ (x >> 16)) * 0x7FEB352DULL) & 0xFFFFFFFFULL;
	x = ((x ^ (x >> 15)) * 0x846CA68BULL) & 0xFFFFFFFFULL;
	x ^= x >> 16;
	return (double)(int64_t)(x % 10000) / 10000.0;
}

double NucleoPersonajes::sorteo(int64_t semilla, int64_t sem, int64_t tipo, const String &id) const {
	return azar(semilla, sem, tipo, id); // (para tests/test_nativo.gd)
}

Array NucleoPersonajes::buscar(const Dictionary &todos, const Array &elenco, const Array &gabinete, const Dictionary &vividos, const Dictionary &grupos,
		const Dictionary &ministros, int64_t semilla, int64_t sem) {
	// = ArcosPersonajes._buscar hasta elegir el arco: [tipo, personaje] o [] (abrirlo sigue en GDScript: efectos, textos y registro).
	// vividos: los de este gobierno; grupos: id -> grupo de su ficha base (solo se mira para la traición).
	static const char *PRIORIDAD[6] = { "renuncia", "escandalo_marcado", "traicion", "reconciliacion", "ascenso", "escandalo" };
	Array res;
	if (!arcos_listos) {
		return res;
	}
	const Array vacio;
	int mejor = 6;
	String quien;
	std::vector<std::pair<String, double>> esc_cand;
	double esc_total = 0.0;
	auto tiene = [](const Array &viv, const Variant &t) { return !viv.is_empty() && viv.has(t); };
	for (int64_t i = 0; i < elenco.size(); i++) {
		Variant id = elenco[i];
		Variant stv = todos.get(id, Variant());
		if (stv.get_type() == Variant::NIL) {
			continue;
		}
		Dictionary st = stv;
		if (st.has(k_fuera)) {
			continue;
		}
		Array viv = vividos.get(id, vacio);
		bool es_min = gabinete.has(id);
		double leal = st[k_lealtad];
		double rel = st[k_relacion];
		double amb = st[k_ambicion];
		Variant rasgo = st[k_rasgo];
		int k = -1;
		if (es_min && !tiene(viv, s_renuncia) && (leal <= arc.ren_leal || rel <= arc.ren_rel)) {
			k = 0;
		} else if (mejor > 1 && es_min && st.has(k_esc) && !tiene(viv, s_escandalo)) {
			k = 1;
		} else if (mejor > 2 && leal <= arc.tra_leal && amb >= arc.tra_amb && !tiene(viv, s_traicion) && !arc.tra_excluidos.has(grupos.get(id, s_vacio)) &&
				azar(semilla, sem, 1, id) < arc.tra_prob * (double)arc.tra_mult.get(rasgo, 1.0)) {
			k = 2;
		} else if (mejor > 3 && st.has(k_herida) && rel >= arc.rec_rel && leal >= arc.rec_leal && !tiene(viv, s_reconciliacion)) {
			k = 3;
		} else if (mejor > 4 && es_min && (double)st[k_competencia] >= arc.asc_comp && leal >= arc.asc_leal &&
				amb >= arc.asc_amb - (rasgo == s_ambicioso ? arc.asc_rebaja : 0.0) && (int64_t)st[k_exitos] >= arc.asc_exitos &&
				!tiene(viv, s_ascenso) && azar(semilla, sem, 2, id) < arc.asc_prob) {
			k = 4;
		} else if (mejor > 5 && es_min && !tiene(viv, s_escandalo)) {
			double riesgo = ((Dictionary)ministros[id]).get(k_riesgo, 0.0);
			double pe = (arc.esc_base + arc.esc_riesgo * riesgo) * (double)arc.esc_mult.get(rasgo, 1.0);
			esc_cand.push_back(std::make_pair(String(id), pe));
			esc_total += pe;
		}
		if (k >= 0 && k < mejor) {
			mejor = k;
			quien = id;
			if (k == 0) {
				break;
			}
		}
	}
	if (quien == "" && !esc_cand.empty()) {
		double u = azar(semilla, sem, 3, String());
		if (u < esc_total) {
			for (const auto &x : esc_cand) {
				u -= x.second;
				if (u < 0.0) {
					quien = x.first;
					break;
				}
			}
			mejor = 5;
		}
	}
	if (quien != "") {
		res.append(String(mejor == 1 ? "escandalo" : PRIORIDAD[mejor]));
		res.append(quien);
	}
	return res;
}

Dictionary NucleoPersonajes::estado(Dictionary &todos, const Variant &id, Object *prof) const {
	// = `todos.get(id)` y, si aún no tiene ficha viva, ProfundidadPersonajes.estado_de(id, true) (la crea; {} si no existe el personaje).
	Variant stv = todos.get(id, Variant());
	if (stv.get_type() != Variant::NIL) {
		return stv;
	}
	return prof->call(m_estado_de, String(id), true);
}

void NucleoPersonajes::recordar_en(Dictionary &st, int tipo, const String &ref, int64_t sem) const {
	// = ProfundidadPersonajes.recordar_en con la semana ya conocida.
	const Variant &vt = nom_tipo[tipo];
	Array mem = st[k_memoria];
	int64_t n = mem.size();
	if (n > 0 && menores.has(vt) && ((Dictionary)mem[n - 1])[k_tipo] == vt) {
		mem.pop_back();
		n -= 1;
	}
	if (n > 0 && sem - (int64_t)((Dictionary)mem[0])[k_semana] > mem_olvido) {
		while (!mem.is_empty() && sem - (int64_t)((Dictionary)mem[0])[k_semana] > mem_olvido) {
			mem.pop_front();
		}
		n = mem.size();
	}
	if (n >= mem_max) {
		int64_t k = 0;
		while (k < n && !menores.has(((Dictionary)mem[k])[k_tipo])) {
			k += 1;
		}
		mem.remove_at(k < n ? k : 0);
	}
	Dictionary e;
	e[k_semana] = sem;
	e[k_tipo] = vt;
	e[k_ref] = ref;
	mem.append(e);
}

bool NucleoPersonajes::aplicar(Dictionary &st, const std::vector<Hecho> &lista, const std::vector<String> &refs, bool recordar, int64_t sem) const {
	// = ProfundidadPersonajes.aplicar (Hecho.ref no se usa aquí: la referencia ya resuelta va en refs).
	const std::vector<Vec> &por = vec[rasgo_de(st[k_rasgo])];
	double le = 0.0, re = 0.0, am = 0.0, co = 0.0, hu = 0.0, ex = 0.0;
	bool algo = false;
	for (size_t i = 0; i < lista.size(); i++) {
		const Hecho &x = lista[i];
		if (x.tipo < 0 || !por[x.tipo].valido) {
			continue;
		}
		const double *v = por[x.tipo].v;
		algo = true;
		const double n = x.veces;
		le += v[0] * n;
		re += v[1] * n;
		am += v[2] * n;
		co += v[3] * n;
		hu += v[4] * n;
		ex += v[5] * n;
		if (recordar) {
			recordar_en(st, x.tipo, refs[i], sem);
		}
	}
	if (!algo) {
		return false;
	}
	auto mover = [&st](const Variant &k, double d, double a, double b) { // una sola búsqueda: lee y escribe en su lugar
		Variant &v = st[k];
		v = clampf((double)v + d, a, b);
	};
	mover(k_lealtad, le, 0.0, 100.0);
	mover(k_relacion, re, 0.0, 100.0);
	mover(k_ambicion, am, 0.0, 100.0);
	mover(k_competencia, co, 0.0, 100.0);
	if (hu != 0.0) {
		mover(k_humor, hu, -hmax, hmax);
	}
	if (ex != 0.0) {
		st[k_exitos] = (int64_t)st[k_exitos] + (int64_t)std::round(ex);
	}
	return true;
}

bool NucleoPersonajes::es_hacienda(const Variant &id, Object *prof) {
	// = ProfundidadPersonajes.es_hacienda (la respuesta de GDScript, guardada por id como allá).
	Variant h = hacienda.get(id, Variant());
	if (h.get_type() == Variant::NIL) {
		h = prof->call(m_es_hacienda, String(id));
		hacienda[id] = h;
	}
	return h;
}

Variant NucleoPersonajes::animo_de(const Dictionary &st, const Variant &id, bool crisis, bool sin_caja, Object *prof) {
	// = ProfundidadPersonajes.animo_de con las señales de la semana.
	return animo_con(st[k_humor], st[k_relacion], st, id, crisis, sin_caja, prof);
}

Variant NucleoPersonajes::animo_con(double hum, double rel, const Dictionary &st, const Variant &id, bool crisis, bool sin_caja, Object *prof) {
	const Variant &arco = st[k_arco];
	const bool con_arco = arco.booleanize(); // sin arco abierto (lo común) el texto está vacío y no hay nada que comparar
	if (hum <= an_mh || rel <= an_mr || (con_arco && arco == s_traicion)) {
		return s_molesto;
	}
	if (crisis || (con_arco && (arco == s_escandalo || arco == s_renuncia)) || (sin_caja && es_hacienda(id, prof))) {
		return s_preocupado;
	}
	if (hum >= an_ch || rel >= an_cr) {
		return s_contento;
	}
	return s_neutral;
}

int NucleoPersonajes::pid_de(const Variant &id) {
	Variant c = cod_pid.get(id, Variant());
	if (c.get_type() != Variant::NIL) {
		return (int)(int64_t)c;
	}
	const int n = (int)pids.size();
	cod_pid[id] = (int64_t)n;
	pids.push_back(id);
	pos_acc.push_back(-1);
	return n;
}

void NucleoPersonajes::sumar(std::vector<Acum> &acc, const Variant &id, int tipo, const Variant &ref, bool es_carta, int64_t n) {
	sumar_pid(acc, pid_de(id), tipo, ref, es_carta, n);
}

void NucleoPersonajes::sumar_pid(std::vector<Acum> &acc, int pid, int tipo, const Variant &ref, bool es_carta, int64_t n) {
	// = HechosPersonajes._sumar
	if (pos_acc[pid] < 0) {
		pos_acc[pid] = (int)acc.size();
		acc.push_back(Acum());
		acc.back().id = pids[pid];
		acc.back().pid = pid;
	}
	std::vector<Hecho> &hechos = acc[pos_acc[pid]].hechos;
	for (Hecho &h : hechos) {
		if (h.tipo == tipo) {
			h.n += n;
			h.ref = ref;
			h.es_carta = es_carta;
			return;
		}
	}
	hechos.push_back(Hecho());
	Hecho &h = hechos.back();
	h.tipo = tipo;
	h.n = n;
	h.ref = ref;
	h.es_carta = es_carta;
}

void NucleoPersonajes::gabinete_al_dia(const Array &gabinete) {
	// El titular de cada área vale mientras no cambie el gabinete: se compara una vez por lectura.
	if (!(gab_tit == gabinete)) {
		gab_tit = gabinete.duplicate();
		tit = Dictionary();
	}
}

String NucleoPersonajes::titular(const Dictionary &cartas, const Variant &cid, Object *gab) {
	// = HechosPersonajes._titular; el titular de cada área se pide a MotorGabinete.titular una vez por gabinete (gabinete_al_dia).
	const Dictionary nada;
	Dictionary c = cartas.get(cid, nada);
	if (c.is_empty()) {
		return String();
	}
	Variant cat = c[k_categoria];
	Variant t = tit.get(cat, Variant());
	if (t.get_type() == Variant::NIL) {
		t = gab->call(m_titular, String(cat));
		tit[cat] = t;
	}
	return t;
}

String NucleoPersonajes::de_ministerio(const String &slot, const Array &gabinete, const Dictionary &ministros, const Variant &k_ministerio) {
	// = MotorGabinete.de_ministerio (con slot_de en línea)
	for (int64_t i = 0; i < gabinete.size(); i++) {
		Variant id = gabinete[i];
		String sl = ministros.has(id) ? String(((Dictionary)ministros[id]).get(k_ministerio, id)) : String(id);
		if (sl == slot) {
			return id;
		}
	}
	return String();
}

String NucleoPersonajes::titulo(const Dictionary &cartas, const Variant &cid) const {
	// = HechosPersonajes.titulo
	const Dictionary nada;
	return String(((Dictionary)cartas.get(cid, nada)).get(k_titulo, cid));
}

void NucleoPersonajes::agenda(const Dictionary &cartas, const String &cid, std::vector<Acum> &acc, int64_t n) {
	// = HechosPersonajes._agenda: las filas de la carta y las de su categoría de quienes no tienen fila propia para la carta.
	const Dictionary nada;
	const Variant ref = cid;
	const Variant ic = cod_agenda.get(ref, Variant());
	const std::vector<Punto> *por_carta = nullptr;
	if (ic.get_type() != Variant::NIL) {
		por_carta = &puntos[(size_t)(int64_t)ic];
		for (const Punto &p : *por_carta) {
			sumar_pid(acc, p.pid, p.tipo, ref, true, n);
		}
	}
	const Dictionary c = cartas.get(ref, nada);
	const Variant ig = cod_agenda.get(c.get(k_categoria, s_vacio), Variant());
	if (ig.get_type() == Variant::NIL) {
		return;
	}
	for (const Punto &p : puntos[(size_t)(int64_t)ig]) {
		bool ya = false;
		if (por_carta != nullptr) {
			for (const Punto &q : *por_carta) {
				ya = ya || q.pid == p.pid;
			}
		}
		if (!ya) {
			sumar_pid(acc, p.pid, p.tipo, ref, true, n);
		}
	}
}

void NucleoPersonajes::repartir(std::vector<Carta> &cartas_j, std::vector<Acum> &acc, const Dictionary &cartas, Object *gab) {
	// = HechosPersonajes._repartir
	for (const Carta &x : cartas_j) {
		String mid = x.ministro;
		String t = mid != "" ? mid : titular(cartas, String(x.cid), gab);
		if (t != "") {
			sumar(acc, t, t_carta, x.cid, true, x.n);
		}
		if (hay_agendas) {
			agenda(cartas, String(x.cid), acc, x.n);
		}
	}
	cartas_j.clear();
}

void NucleoPersonajes::leer(const Dictionary &mt_c, const Array &reg, const Dictionary &todos_c, const Dictionary &tocados_c, int64_t sem,
		const Array &gabinete, const Dictionary &ministros, const Dictionary &cartas, Object *prof, Object *gab, Object *arcos) {
	// = HechosPersonajes.leer hasta las reacciones de grupo (las promesas cumplidas siguen en GDScript, después).
	Dictionary mt = mt_c;
	Dictionary todos = todos_c;
	Dictionary tocados = tocados_c;
	const Dictionary nada;
	int64_t desde = (int64_t)mt[k_cursor];
	if (desde > reg.size()) {
		desde = 0;
	}
	mt[k_cursor] = reg.size();
	gabinete_al_dia(gabinete);
	std::vector<String> fallos;
	std::vector<Acum> acc;
	std::vector<Carta> cartas_j;
	std::vector<std::pair<int, int64_t>> grupos;
	std::vector<Variant> marcar;
	auto con_fallo = [&fallos](const String &id) {
		for (const String &f : fallos) {
			if (f == id) {
				return;
			}
		}
		fallos.push_back(id);
	};
	auto mas_grupo = [&grupos](int t) {
		for (auto &x : grupos) {
			if (x.first == t) {
				x.second += 1;
				return;
			}
		}
		grupos.push_back(std::make_pair(t, (int64_t)1));
	};
	for (int64_t i = desde; i < reg.size(); i++) {
		const Dictionary a = reg[i];
		Variant cv = cod_accion.get(a[k_tipo], Variant());
		if (cv.get_type() == Variant::NIL) {
			continue;
		}
		int cod = (int)(int64_t)cv;
		if (cod == A_CARTA) {
			const Dictionary dc = a[k_detalle];
			if (a[k_etapa] != k_gobierno) {
				continue;
			}
			if (!(bool)dc[k_delegada]) {
				Variant cid = dc[k_id];
				bool hallada = false;
				for (Carta &x : cartas_j) {
					if (x.cid == cid) {
						x.n += 1;
						x.ministro = dc[k_ministro];
						hallada = true;
						break;
					}
				}
				if (!hallada) {
					Carta x;
					x.cid = cid;
					x.n = 1;
					x.ministro = dc[k_ministro];
					cartas_j.push_back(x);
				}
				continue;
			}
			String mid = dc.get(k_ministro, s_vacio);
			String cid = dc[k_id];
			if (mid != "") {
				bool fallo = false;
				for (size_t f = 0; f < fallos.size(); f++) {
					if (fallos[f] == mid) {
						fallo = true;
						fallos.erase(fallos.begin() + f);
						break;
					}
				}
				sumar(acc, mid, fallo ? t_delegacion_fallida : t_delegacion, cid, true, 1);
			}
			if (hay_agendas) {
				agenda(cartas, cid, acc, 1);
			}
			continue;
		}
		if (a[k_etapa] != k_gobierno) {
			continue;
		}
		const Dictionary d = a[k_detalle];
		switch (cod) {
			case A_DELEGACION_ANULADA:
				con_fallo(String(d[k_ministro]));
				break;
			case A_ESCANDALO_MINISTRO: {
				String mn = d[k_ministro];
				con_fallo(mn);
				sumar(acc, mn, t_escandalo, ((Dictionary)ministros.get(mn, nada)).get(k_cartera, s_vacio), false, 1);
				Variant raw = d[k_ministro];
				bool ya = false;
				for (const Variant &x : marcar) {
					ya = ya || x == raw;
				}
				if (!ya) {
					marcar.push_back(raw);
				}
				break;
			}
			case A_PRESUPUESTO_INCIDENTE: {
				String mid = de_ministerio(String(d[k_slot]), gabinete, ministros, k_ministerio);
				if (mid != "") {
					sumar(acc, mid, t_escandalo, s_presupuesto_extra, false, 1);
				}
				break;
			}
			case A_VOTACION: {
				String sp = titular(cartas, String(d[k_carta]), gab);
				int tv = (bool)d[k_aprobada] ? t_ley_aprobada : t_ley_rechazada;
				if (sp != "") {
					sumar(acc, sp, tv, d[k_carta], true, 1);
				}
				mas_grupo(tv);
				break;
			}
			case A_VETO: { // = HechosPersonajes._veto
				String res = d[k_resultado];
				String slot = mociones.get(String(d[k_mocion]), s_vacio);
				String mid = slot != "" ? de_ministerio(slot, gabinete, ministros, k_ministerio) : String();
				String titm = titulos_mocion.get(String(d[k_mocion]), d[k_mocion]);
				if (res == String(s_vetada) || res == String(s_insistida)) {
					if (mid != "") {
						sumar(acc, mid, t_veto, titm, false, 1);
					}
					mas_grupo(t_veto);
				} else if (res == String(s_promulgada) && mid != "") {
					sumar(acc, mid, t_promulgo, titm, false, 1);
				}
				break;
			}
			case A_CONSULTA: { // = HechosPersonajes.CONSULTA
				Variant op = d[k_opcion];
				int tipo = op == s_aprobar ? t_consejo_aceptado : (op == s_presupuesto ? t_presupuesto : (op == s_posponer ? t_consejo_ignorado : -1));
				String mn = d[k_ministro];
				if (tipo >= 0 && gabinete.has(mn)) {
					sumar(acc, mn, tipo, ((Dictionary)ministros[mn])[k_cartera], false, 1);
				}
				break;
			}
			case A_PRESUPUESTO_ASIGNADO: {
				String mp = de_ministerio(String(d[k_slot]), gabinete, ministros, k_ministerio);
				if (mp != "") {
					sumar(acc, mp, t_presupuesto, ((Dictionary)ministros[mp])[k_cartera], false, 1);
				}
				break;
			}
			case A_RENUNCIA:
				repartir(cartas_j, acc, cartas, gab);
				prof->call(m_salida, String(d[k_ministro]), false);
				break;
			case A_REMOCION_MINISTRO:
				repartir(cartas_j, acc, cartas, gab);
				prof->call(m_salida, String(d[k_sale]), true);
				break;
			case A_ASESOR_DESPEDIDO:
				prof->call(m_salida, String(d[k_id]), false);
				break;
			default:
				break;
		}
	}
	repartir(cartas_j, acc, cartas, gab);
	for (const Variant &mid : marcar) {
		arcos->call(m_marcar_escandalo, String(mid));
	}
	for (const Acum &e : acc) {
		pos_acc[e.pid] = -1; // la próxima lectura parte de cero
	}
	Dictionary guardados = mt[k_acum]; // hechos cotidianos que esperan al pase (DerivaPersonajes.pase)
	std::vector<Hecho> lista;
	std::vector<String> refs;
	for (const Acum &e : acc) {
		lista.clear();
		refs.clear();
		for (const Hecho &x : e.hechos) {
			if (!acumulado[x.tipo]) {
				lista.push_back(x);
				lista.back().veces = (double)x.n;
				refs.push_back(x.es_carta ? titulo(cartas, String(x.ref)) : String(x.ref));
				continue;
			}
			Variant gv = guardados.get(e.id, Variant());
			Dictionary g;
			if (gv.get_type() == Variant::NIL) {
				guardados[e.id] = g;
			} else {
				g = gv;
			}
			Variant yav = g.get(nom_tipo[x.tipo], Variant());
			if (yav.get_type() == Variant::NIL) {
				Array nx;
				nx.append(x.n);
				nx.append(x.ref);
				nx.append(x.es_carta);
				g[nom_tipo[x.tipo]] = nx;
			} else {
				Array ya = yav;
				ya[0] = (int64_t)ya[0] + x.n;
				ya[1] = x.ref;
				ya[2] = x.es_carta;
			}
		}
		if (!lista.empty()) { // = ProfundidadPersonajes.hechos en la lectura (el ánimo se fija al final)
			Dictionary st = estado(todos, e.id, prof);
			if (!st.is_empty() && aplicar(st, lista, refs, true, sem)) {
				tocados[e.id] = true;
			}
		}
	}
	for (const auto &tg : grupos) { // = HechosPersonajes._grupos
		const std::vector<Miembro> &l = grupo[tg.first];
		for (const Miembro &x : l) {
			Dictionary st = estado(todos, x.id, prof);
			st[k_humor] = clampf((double)st[k_humor] + x.dl * (double)tg.second, -hmax, hmax);
			tocados[x.id] = true;
		}
	}
}

void NucleoPersonajes::pase(const Dictionary &todos_c, const Array &elenco, const PackedFloat64Array &k, const PackedFloat64Array &par, bool crisis,
		bool sin_caja, const Dictionary &acum, int64_t sem, const Dictionary &cartas, Object *prof) {
	// = DerivaPersonajes.pase desde el recorrido del elenco. k: por personaje [ambición base, competencia base, ¿de hacienda? (1/0), lealtad
	// objetivo]; par: [k_leal, k_rel, k_amb, k_comp, decae, h_crisis, h_caja, hmax] ya calculados en GDScript.
	Dictionary todos = todos_c;
	const double k_leal = par[0], k_rel = par[1], k_amb = par[2], k_comp = par[3], decae = par[4], h_crisis = par[5], h_caja = par[6];
	const double hm = par[7];
	const bool hcrisis = h_crisis != 0.0;
	const bool hcaja = h_caja != 0.0;
	std::vector<Hecho> lista;
	std::vector<String> refs;
	for (int64_t i = 0; i < elenco.size(); i++) {
		Variant id = elenco[i];
		Dictionary st = estado(todos, id, prof);
		if (st.is_empty()) {
			continue;
		}
		st.erase(k_fuera);
		const double kb_amb = k[4 * i], kb_comp = k[4 * i + 1], kb_obj = k[4 * i + 3];
		const bool hac = k[4 * i + 2] != 0.0;
		Variant &v_leal = st[k_lealtad]; // cada valor se busca una vez: se lee y se escribe en su lugar
		double leal = v_leal;
		leal += (kb_obj - leal) * k_leal;
		v_leal = leal;
		Variant &v_rel = st[k_relacion];
		const double rel = v_rel;
		v_rel = clampf(rel + (leal - rel) * k_rel, 0.0, 100.0);
		Variant &v_amb = st[k_ambicion];
		const double amb = v_amb;
		v_amb = amb + (kb_amb - amb) * k_amb;
		Variant &v_comp = st[k_competencia];
		const double comp = v_comp;
		v_comp = comp + (kb_comp - comp) * k_comp;
		Variant &v_hum = st[k_humor];
		double hum = (double)v_hum * decae;
		if (hcrisis || (hcaja && hac)) {
			double mult = humor_rasgo[rasgo_de(st[k_rasgo])];
			hum += h_crisis * mult + (hac ? h_caja * mult : 0.0);
		}
		v_hum = clampf(hum, -hm, hm);
		Variant acv = acum.get(id, Variant());
		if (acv.get_type() != Variant::NIL) {
			Dictionary ac = acv;
			Array ts = ac.keys();
			if (ts.is_empty()) { // (en GDScript un pase con un acumulado vacío se cae: no ocurre)
				st[k_animo] = animo_de(st, id, crisis, sin_caja, prof);
				continue;
			}
			lista.clear();
			refs.clear();
			Variant top = s_vacio;
			int64_t top_n = 0;
			Array top_x;
			for (int64_t j = 0; j < ts.size(); j++) {
				Array x = ac[ts[j]];
				Hecho h;
				h.tipo = tipo_de(ts[j]);
				h.veces = (double)x[0];
				lista.push_back(h);
				refs.push_back(String());
				int64_t c = x[0];
				if (String(top) == "" || c > top_n) {
					top = String(ts[j]);
					top_n = c;
					top_x = x;
				}
			}
			aplicar(st, lista, refs, false, sem);
			String ref = top_x[1];
			int tt = tipo_de(top);
			recordar_en(st, tt, top_x.size() > 2 && (bool)top_x[2] ? titulo(cartas, ref) : ref, sem);
			st[k_animo] = animo_de(st, id, crisis, sin_caja, prof);
			continue;
		}
		st[k_animo] = animo_con(v_hum, v_rel, st, id, crisis, sin_caja, prof); // sin hechos guardados: el humor y la relación recién escritos
	}
}

void NucleoPersonajes::animos(const Dictionary &todos, const Variant &ids, bool crisis, bool sin_caja, Object *prof) {
	// = el cierre de la lectura en ProfundidadPersonajes.amanecer (ids: el conjunto de quienes tuvieron algún hecho) y el recálculo de
	// _si_cambian_senales (ids: el elenco): fija el ánimo de cada uno que tenga ficha viva.
	Array ks = ids.get_type() == Variant::DICTIONARY ? ((Dictionary)ids).keys() : (Array)ids;
	for (int64_t i = 0; i < ks.size(); i++) {
		Variant stv = todos.get(ks[i], Variant());
		if (stv.get_type() != Variant::NIL) {
			Dictionary st = stv;
			st[k_animo] = animo_de(st, ks[i], crisis, sin_caja, prof);
		}
	}
}
