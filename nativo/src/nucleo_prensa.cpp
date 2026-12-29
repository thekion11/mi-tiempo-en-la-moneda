// Ruta nativa de la prensa y las encuestas. Cada función dice a qué función de GDScript replica; los comentarios «=» marcan
// equivalencias que importan para que el resultado sea idéntico (orden de operaciones, claves y tipos de los diccionarios).
#include "nucleo_prensa.h"

#include <godot_cpp/core/class_db.hpp>

#include "aritmetica.h"

using namespace godot;
using namespace nucleo;

enum TipoAccion {
	T_CARTA,
	T_VOTACION,
	T_PRESENTAR,
	T_VETO,
	T_ESCANDALO_MINISTRO,
	T_RENUNCIA,
	T_REMOCION_MINISTRO,
	T_COALICION_RUPTURA,
	T_EVENTO,
	T_DECISION,
	T_VOCERIA,
	T_RED_SOCIAL,
	T_OBRA_TERMINADA,
	T_VISITA_ESTADO,
	T_IMPUESTOS,
	T_BALA,
	T_DELEGACION_ANULADA,
	T_CADENA_NACIONAL,
	T_TENDENCIA_VIRAL,
	T_TRATADO_CIERRE,
	T_MOVILIZACION,
	T_CASO_CORRUPCION,
	T_FACCION,
	T_BANCO_CENTRAL,
	T_GIRA,
	T_RIVAL_REACCION,
	T_FOCO,
	T_NOCHE,
}; // mismo orden que la lista de configurar()

enum TipoHecho {
	HT_ASUME,
	HT_TRANQUILA,
	HT_CARTA,
	HT_LEY_APROBADA,
	HT_LEY_RECHAZADA,
	HT_PROYECTO,
	HT_VETO,
	HT_ESCANDALO,
	HT_RENUNCIA,
	HT_RUPTURA_COALICION,
	HT_CRISIS,
	HT_EVENTO_BUENO,
	HT_EVENTO,
	HT_RESPUESTA_FALLIDA,
	HT_TRASPIE,
	HT_OBRA_TERMINADA,
	HT_VISITA_EXITO,
	HT_VISITA_FRACASO,
	HT_IMPUESTOS_SUBE,
	HT_IMPUESTOS_BAJA,
	HT_BALA,
	HT_DELEGACION_FALLIDA,
	HT_VIRAL,
	HT_CADENA_NACIONAL,
	HT_APROBACION_SUBE,
	HT_APROBACION_BAJA,
	HT_ECONOMIA_BUENA,
	HT_ECONOMIA_MALA,
	HT_SIN_CAJA,
	HT_N
}; // tipos de hecho que arma esta ruta (todos deben estar en leyes.json › prensa › hechos)
static const char *NOMBRE_HT[HT_N] = { "asume", "tranquila", "carta", "ley_aprobada", "ley_rechazada", "proyecto", "veto", "escandalo", "renuncia", "ruptura_coalicion", "crisis", "evento_bueno", "evento", "respuesta_fallida", "traspie", "obra_terminada", "visita_exito", "visita_fracaso", "impuestos_sube", "impuestos_baja", "bala", "delegacion_fallida", "viral", "cadena_nacional", "aprobacion_sube", "aprobacion_baja", "economia_buena", "economia_mala", "sin_caja" };

static const int64_t VERSION_PRENSA = 4; // sube cada vez que cambia la interfaz o el cálculo (sim/nativo.gd la exige igual)

void NucleoPrensa::_bind_methods() {
	ClassDB::bind_method(D_METHOD("version"), &NucleoPrensa::version);
	ClassDB::bind_method(D_METHOD("configurar", "cfg", "eco_ids", "ini_indicadores", "catalogo_leyes"), &NucleoPrensa::configurar);
	ClassDB::bind_method(D_METHOD("amanecer", "st", "reg", "sem", "turno", "ciclo", "semilla", "indicadores", "vals", "pv", "rels", "catalogos"), &NucleoPrensa::amanecer);
	ClassDB::bind_method(D_METHOD("publicar", "extra", "st", "vals", "apr", "sem", "turno", "semilla"), &NucleoPrensa::publicar);
	ClassDB::bind_static_method("NucleoPrensa", D_METHOD("fnv32_mas", "h", "texto"), &NucleoPrensa::fnv32_mas);
	ClassDB::bind_static_method("NucleoPrensa", D_METHOD("snapped", "x", "paso"), &NucleoPrensa::snapped);
}

NucleoPrensa::NucleoPrensa() {
	k_tipo = String("tipo");
	k_ref = String("ref");
	k_prensa = String("prensa");
	k_cat = String("cat");
	k_cifra = String("cifra");
	k_etapa = String("etapa");
	k_detalle = String("detalle");
	k_gobierno = String("gobierno");
	k_id = String("id");
	k_costo = String("costo");
	k_categoria = String("categoria");
	k_titulo = String("titulo");
	k_carta = String("carta");
	k_aprobada = String("aprobada");
	k_resultado = String("resultado");
	k_mocion = String("mocion");
	k_ministro = String("ministro");
	k_cartera = String("cartera");
	k_alias = String("alias");
	k_nuevo = String("nuevo");
	k_entra = String("entra");
	k_nombre = String("nombre");
	k_aplicado = String("aplicado");
	k_votacion = String("votacion");
	k_efectos_base = String("efectos_base");
	k_ind = String("ind");
	k_delta = String("delta");
	k_evento = String("evento");
	k_mal = String("mal");
	k_exito = String("exito");
	k_pais = String("pais");
	k_dir = String("dir");
	k_cursor = String("cursor");
	k_ciclo = String("ciclo");
	k_foto = String("foto");
	k_cats = String("cats");
	k_ediciones = String("ediciones");
	k_apr = String("apr");
	k_fiscal = String("fiscal");
	k_eco = String("eco");
	k_semana = String("semana");
	k_turno = String("turno");
	k_hechos = String("hechos");
	k_posturas = String("posturas");
	k_columna = String("columna");
	k_efecto = String("efecto");
	k_medio = String("medio");
	k_autor = String("autor");
	k_tema = String("tema");
	k_tono = String("tono");
	k_h = String("h");
	k_aprobacion = String("aprobacion");
	k_enc = String("enc");
	k_aprob = String("aprob");
	k_real = String("real");
	k_temas = String("temas");
	k_encuestas_prensa = String("encuestas_prensa");
	k_cohesion = String("cohesion");
	k_capital = String("capital");
	s_vacio = String("");
	s_tranquila = String("tranquila");
}

int64_t NucleoPrensa::version() const {
	return VERSION_PRENSA;
}

int64_t NucleoPrensa::fnv32_mas(int64_t h, const String &texto) {
	return nucleo::fnv32_mas(h, texto);
}

double NucleoPrensa::snapped(double x, double paso) {
	return snappedf(x, paso);
}

double NucleoPrensa::num(const Variant &v) {
	return (double)v; // = float(v) de GDScript (entero o flotante)
}

bool NucleoPrensa::configurar(const Dictionary &c, const Array &eco_ids, const Dictionary &ini, const Dictionary &leyes) {
	// = las lecturas de cfg() de MotorPrensa y de _cfg()/_temas de Encuestadoras, hechas una vez.
	tipo_idx = Dictionary();
	peso.clear();
	valencia.clear();
	Dictionary hs = c["hechos"];
	Array hk = hs.keys();
	for (int64_t i = 0; i < hk.size(); i++) {
		Dictionary d = hs[hk[i]];
		tipo_idx[hk[i]] = (int64_t)peso.size();
		peso.push_back(num(d["peso"]));
		valencia.push_back(num(d["valencia"]));
	}
	nombre_ht.clear();
	idx_ht.clear();
	for (int t = 0; t < HT_N; t++) {
		String nom = NOMBRE_HT[t];
		if (!tipo_idx.has(nom)) {
			return false; // un tipo de hecho sin peso en los datos: GDScript fallaría igual; mejor no usar la ruta nativa
		}
		nombre_ht.push_back(nom);
		idx_ht.push_back((int)(int64_t)tipo_idx[nom]);
	}
	for (int64_t i = 0; i < hk.size(); i++) { // los demás tipos de los datos (giras, rival, foco, noche…: los deja el módulo en «prensa»), tras los fijos
		String nom = hk[i];
		bool fijo = false;
		for (int t = 0; t < HT_N; t++) {
			if (nom == NOMBRE_HT[t]) {
				fijo = true;
				break;
			}
		}
		if (!fijo) {
			nombre_ht.push_back(nom);
			idx_ht.push_back((int)i);
		}
	}
	medios.clear();
	con_personaje.clear();
	cat_idx = Dictionary();
	Array ms = c["medios"];
	for (int64_t i = 0; i < ms.size(); i++) {
		Dictionary md = ms[i];
		Medio m;
		m.id = md["id"];
		m.personaje = String(md.get("personaje", s_vacio));
		m.alcance = num(md["alcance"]);
		m.interes = md["interes"];
		Array ks = m.interes.keys();
		for (int64_t j = 0; j < ks.size(); j++) {
			String k = ks[j];
			if (k.begins_with("cat:")) {
				m.interes_cat[k.substr(4)] = m.interes[ks[j]]; // = it.get("cat:" + cat): la misma búsqueda sin armar el texto
			}
		}
		m.simpatias = md["simpatias"];
		// tablas por índice: interés por tipo de hecho (1 si no figura), y por categoría el interés y la simpatía (1 y 0 si no figuran)
		m.it_tipo.assign(peso.size(), 1.0);
		for (int64_t j = 0; j < ks.size(); j++) {
			if (tipo_idx.has(ks[j])) {
				m.it_tipo[(size_t)(int64_t)tipo_idx[ks[j]]] = num(m.interes[ks[j]]);
			}
		}
		Array cks = m.interes_cat.keys();
		cks.append_array(m.simpatias.keys());
		for (int64_t j = 0; j < cks.size(); j++) {
			if (!cat_idx.has(cks[j])) {
				int64_t nuevo = cat_idx.size();
				cat_idx[cks[j]] = nuevo;
			}
		}
		m.con_periodista = !m.personaje.is_empty();
		if (m.con_periodista) {
			con_personaje.push_back((int)i);
		}
		medios.push_back(m);
	}
	for (Medio &m : medios) { // ya se conocen todas las categorías
		int64_t nc = cat_idx.size();
		m.it_cat.assign((size_t)nc, 1.0);
		m.simp.assign((size_t)nc, 0.0);
		Array ks = cat_idx.keys();
		for (int64_t j = 0; j < ks.size(); j++) {
			size_t ci = (size_t)(int64_t)cat_idx[ks[j]];
			if (m.interes_cat.has(ks[j])) {
				m.it_cat[ci] = num(m.interes_cat[ks[j]]);
			}
			if (m.simpatias.has(ks[j])) {
				m.simp[ci] = num(m.simpatias[ks[j]]);
			}
		}
	}
	encuestadoras.clear();
	Array es = c["encuestadoras"];
	for (int64_t i = 0; i < es.size(); i++) {
		Dictionary e = es[i];
		Encuestadora x;
		x.id = String(e["id"]);
		x.desfase = (int64_t)e["desfase"];
		x.cadencia = (int64_t)e["cadencia"];
		x.casa = num(e["efecto_casa"]);
		x.ruido = num(e["ruido"]);
		encuestadoras.push_back(x);
	}
	temas.clear();
	Array ts = c["temas"];
	for (int64_t i = 0; i < ts.size(); i++) {
		Dictionary t = ts[i];
		Tema x;
		x.id = String(t["id"]);
		x.sesgo = num(t["sesgo"]);
		x.cat = String(t["categoria"]);
		Array inds = t["indicadores"];
		for (int64_t j = 0; j < inds.size(); j++) {
			Dictionary d = inds[j];
			String id = d["ind"];
			if (ini.has(id)) {
				IndTema it;
				it.id = id;
				it.peso = num(d["peso"]);
				it.ini = num(ini[id]);
				x.inds.push_back(it);
			}
		}
		temas.push_back(x);
	}
	eco.clear();
	Dictionary ce = c["economia"];
	for (int64_t i = 0; i < eco_ids.size(); i++) {
		Dictionary d = ce[eco_ids[i]];
		EcoCfg x;
		x.id = eco_ids[i];
		x.umbral = num(d["umbral"]);
		x.bueno_si_sube = (bool)d["bueno_si_sube"];
		eco.push_back(x);
	}
	tipos_noticia = Dictionary();
	const char *tipos[] = { "carta", "votacion", "presentar", "veto", "escandalo_ministro", "renuncia", "remocion_ministro", "coalicion_ruptura",
		"evento", "decision", "voceria", "red_social", "obra_terminada", "visita_estado", "impuestos", "bala", "delegacion_anulada",
		"cadena_nacional", "tendencia_viral", "tratado_cierre", "movilizacion", "caso_corrupcion", "faccion", "banco_central", "gira", "rival_reaccion", "foco",
		"noche" }; // = HechosPrensa._TIPOS
	int64_t codigo = 0;
	for (const char *t : tipos) {
		tipos_noticia[String(t)] = codigo++; // el código es el índice en esta lista (switch de leer())
	}
	mociones = Dictionary();
	Dictionary veto = leyes.get("veto", Dictionary());
	Array mos = veto.get("mociones", Array());
	for (int64_t i = 0; i < mos.size(); i++) {
		Dictionary mo = mos[i];
		String id = mo["id"];
		if (!mociones.has(id)) { // = HechosPrensa._mocion: la primera con ese id
			mociones[id] = String(mo["titulo"]);
		}
	}
	Dictionary ext = leyes.get("exterior", Dictionary());
	Dictionary txt = ext.get("textos", Dictionary());
	tratados = txt.get("tratados", Dictionary());
	umbral_favorable = num(c["umbral_favorable"]);
	umbral_hostil = num(c["umbral_hostil"]);
	peso_relacion = num(c["peso_relacion"]);
	relacion_neutra = num(c["relacion_neutra"]);
	aprobacion_cambio_min = num(c["aprobacion_cambio_min"]);
	sin_caja_umbral = num(c["sin_caja_umbral"]);
	umbral_evento = num(c["umbral_evento"]);
	columna_umbral = num(c["columna_umbral"]);
	Dictionary inf = c["influencia"];
	inf_umbral_postura = num(inf["umbral_postura"]);
	inf_umbral_relacion = num(inf["umbral_relacion"]);
	inf_por_titular = num(inf["por_titular"]);
	inf_tope = num(inf["tope_semana"]);
	temas_tope = num(c["temas_tope"]);
	temas_bono_carta = num(c["temas_bono_carta"]);
	temas_tope_cartas = num(c["temas_tope_cartas"]);
	historial_ediciones = (int64_t)c["historial_ediciones"];
	hechos_por_edicion = (int64_t)c["hechos_por_edicion"];
	columna_cada = (int64_t)c["columna_cada"];
	temas_semanas_cartas = (int64_t)c["temas_semanas_cartas"];
	historial_encuestas = (int64_t)c["historial_encuestas"];
	listo = true;
	return true;
}

NucleoPrensa::Hecho NucleoPrensa::H(int ht, const Variant &ref, const Variant &cat, double cifra) const {
	// = HechosPrensa._hecho(tipo, ref: String, cat: String, cifra: float), sin armar todavía el diccionario (solo los que quedan
	// en la edición lo necesitan: dict_de()).
	Hecho h;
	h.ht = ht;
	h.ref = ref.get_type() == Variant::STRING ? ref : Variant(String(ref));
	h.cat = cat.get_type() == Variant::STRING ? cat : Variant(String(cat));
	h.cifra = cifra;
	return h;
}

int NucleoPrensa::ht_de(const String &nombre) const {
	for (int t = 0; t < (int)nombre_ht.size(); t++) {
		if (nombre_ht[(size_t)t] == nombre) {
			return t;
		}
	}
	return -1;
}

Dictionary NucleoPrensa::dict_de(const Hecho &h) const {
	// = el diccionario de HechosPrensa._hecho: mismas claves, en el mismo orden y con los mismos tipos.
	Dictionary d;
	d[k_tipo] = nombre_ht[(size_t)h.ht];
	d[k_ref] = h.ref;
	d[k_cat] = h.cat;
	d[k_cifra] = h.cifra;
	return d;
}

double NucleoPrensa::peso_de(const Variant &tipo) const {
	return peso[(int64_t)tipo_idx[tipo]]; // = float(c["hechos"][tipo]["peso"])
}

double NucleoPrensa::valencia_de(const Variant &tipo) const {
	return valencia[(int64_t)tipo_idx[tipo]];
}

String NucleoPrensa::ministro(const Dictionary &ministros, const Variant &id) const {
	// = HechosPrensa._ministro: alias, o la cartera si no tiene.
	Dictionary mi = ministros.get(String(id), Dictionary());
	return String(mi.get(k_alias, mi.get(k_cartera, s_vacio)));
}

int NucleoPrensa::tipo_evento(const Dictionary &evt) const {
	// = HechosPrensa._tipo_evento
	double suma = 0.0;
	Array efs = evt.get(k_efectos_base, Array());
	for (int64_t i = 0; i < efs.size(); i++) {
		Dictionary ef = efs[i];
		Variant ind = String(ef.get(k_ind, s_vacio));
		if (ind == k_aprobacion || ind == k_cohesion || ind == k_capital) {
			suma += num(ef.get(k_delta, 0.0));
		}
	}
	if (suma <= -umbral_evento) {
		return HT_CRISIS;
	}
	if (suma >= umbral_evento) {
		return HT_EVENTO_BUENO;
	}
	return HT_EVENTO;
}

std::vector<NucleoPrensa::Hecho> NucleoPrensa::leer(const Array &reg, int64_t desde, Dictionary &cats, const Dictionary &cartas, const Dictionary &ministros,
		const Dictionary &partidos, const Dictionary &eventos, const Dictionary &paises) const {
	// = HechosPrensa.leer
	std::vector<Hecho> res;
	Dictionary carta_top;
	int64_t costo_top = -1;
	const Dictionary nada;
	int64_t n = reg.size();
	for (int64_t i = desde < 0 ? 0 : desde; i < n; i++) {
		const Dictionary a = reg[i];
		const Variant cod_v = tipos_noticia.get(a[k_tipo], -1);
		const int64_t cod = (int64_t)cod_v;
		if (cod < 0 || a[k_etapa] != k_gobierno) {
			continue;
		}
		const Dictionary d = a[k_detalle];
		Hecho h;
		bool hay = false;
		if (cod == T_CARTA) {
			Dictionary cc = cartas.get(d[k_id], nada);
			String cat = cc.get(k_categoria, s_vacio);
			cats[cat] = (int64_t)cats.get(cat, 0) + 1;
			int64_t costo = (int64_t)d[k_costo];
			if (costo > costo_top) {
				costo_top = costo;
				carta_top = cc;
			}
		} else if (cod == T_VOTACION) {
			Dictionary cv = cartas.get(d[k_carta], nada);
			h = H((bool)d[k_aprobada] ? HT_LEY_APROBADA : HT_LEY_RECHAZADA, cv.get(k_titulo, s_vacio), cv.get(k_categoria, s_vacio), 0.0);
			hay = true;
		} else if (cod == T_PRESENTAR) {
			Dictionary cc = cartas.get(String(d[k_id]), nada);
			h = H(HT_PROYECTO, String(cc.get(k_titulo, s_vacio)), String(cc.get(k_categoria, s_vacio)), 0.0);
			hay = true;
		} else if (cod == T_VETO) {
			String r = d.get(k_resultado, s_vacio);
			if (r == "vetada" || r == "insistida") {
				h = H(HT_VETO, mociones.get(String(d[k_mocion]), s_vacio), s_vacio, 0.0);
				hay = true;
			}
		} else if (cod == T_ESCANDALO_MINISTRO) {
			Dictionary mi = ministros.get(String(d[k_ministro]), nada);
			h = H(HT_ESCANDALO, String(mi.get(k_cartera, s_vacio)), s_vacio, 0.0);
			hay = true;
		} else if (cod == T_RENUNCIA) {
			h = H(HT_RENUNCIA, ministro(ministros, d.get(k_nuevo, s_vacio)), s_vacio, 0.0);
			hay = true;
		} else if (cod == T_REMOCION_MINISTRO) {
			h = H(HT_RENUNCIA, ministro(ministros, d.get(k_entra, s_vacio)), s_vacio, 0.0);
			hay = true;
		} else if (cod == T_COALICION_RUPTURA) {
			Dictionary p = partidos.get(String(d[k_id]), nada);
			h = H(HT_RUPTURA_COALICION, String(p.get(k_nombre, s_vacio)), s_vacio, 0.0);
			hay = true;
		} else if (cod == T_EVENTO) {
			if ((bool)d.get(k_aplicado, true)) {
				Dictionary evt = eventos.get(String(d[k_id]), nada);
				if (!evt.is_empty() && evt.get(k_votacion, Variant()).get_type() == Variant::NIL) {
					h = H(tipo_evento(evt), String(evt.get(k_titulo, s_vacio)), s_vacio, 0.0);
					hay = true;
				}
			}
		} else if (cod == T_DECISION) {
			if ((bool)d.get(k_mal, false)) {
				Dictionary evt = eventos.get(String(d[k_evento]), nada);
				h = H(HT_RESPUESTA_FALLIDA, String(evt.get(k_titulo, s_vacio)), s_vacio, 0.0);
				hay = true;
			}
		} else if (cod == T_VOCERIA) {
			if ((bool)d.get(k_mal, false)) {
				h = H(HT_TRASPIE, String("@traspie_voceria"), s_vacio, 0.0);
				hay = true;
			}
		} else if (cod == T_RED_SOCIAL) {
			if ((bool)d.get(k_mal, false)) {
				h = H(HT_TRASPIE, String("@traspie_redes"), s_vacio, 0.0);
				hay = true;
			}
		} else if (cod == T_OBRA_TERMINADA) {
			h = H(HT_OBRA_TERMINADA, String(d.get(k_nombre, s_vacio)), s_vacio, 0.0);
			hay = true;
		} else if (cod == T_VISITA_ESTADO) {
			Dictionary p = paises.get(String(d[k_pais]), nada);
			h = H((bool)d.get(k_exito, false) ? HT_VISITA_EXITO : HT_VISITA_FRACASO, String(p.get(k_nombre, s_vacio)), s_vacio, 0.0);
			hay = true;
		} else if (cod == T_IMPUESTOS) {
			h = H((int64_t)d.get(k_dir, 0) > 0 ? HT_IMPUESTOS_SUBE : HT_IMPUESTOS_BAJA, String("@impuestos"), s_vacio, 0.0);
			hay = true;
		} else if (cod == T_BALA) {
			h = H(HT_BALA, String("@bala"), s_vacio, 0.0);
			hay = true;
		} else if (cod == T_DELEGACION_ANULADA) {
			h = H(HT_DELEGACION_FALLIDA, ministro(ministros, d[k_ministro]), s_vacio, 0.0);
			hay = true;
		} else if (cod == T_TENDENCIA_VIRAL) {
			h = H(HT_VIRAL, String(d[k_ref]), s_vacio, 0.0);
			hay = true;
		} else if (cod == T_TRATADO_CIERRE) {
			String r = d[k_resultado];
			if (r != "fracaso") {
				Dictionary t = tratados.get(String(d[k_id]), nada);
				h = H(r == "vigente" ? HT_LEY_APROBADA : HT_LEY_RECHAZADA, String(t.get(k_nombre, s_vacio)), String("politica"), 0.0);
				hay = true;
			}
		} else if (cod == T_MOVILIZACION || cod == T_CASO_CORRUPCION || cod == T_FACCION || cod == T_BANCO_CENTRAL || cod == T_GIRA || cod == T_RIVAL_REACCION ||
				cod == T_FOCO || cod == T_NOCHE) {
			// = HechosPrensa: el módulo (gremios, casos, facciones, Banco Central, giras, rival, foco y noche) deja en el detalle el tipo de hecho («prensa») y el titular corto («ref»)
			if (d.has(k_prensa)) {
				const int ht = ht_de(String(d[k_prensa]));
				if (ht >= 0) {
					h = H(ht, String(d[k_ref]), s_vacio, 0.0);
					hay = true;
				}
			}
		} else if (cod == T_CADENA_NACIONAL) {
			h = H(HT_CADENA_NACIONAL, String("@cadena_nacional"), s_vacio, 0.0);
			hay = true;
		}
		if (hay && !String(h.ref).is_empty()) { // un hecho por tipo y referencia (= la clave «tipo|ref»)
			bool visto = false;
			for (const Hecho &v : res) {
				if (v.ht == h.ht && v.ref == h.ref) {
					visto = true;
					break;
				}
			}
			if (!visto) {
				res.push_back(h);
			}
		}
	}
	if (!carta_top.is_empty()) {
		res.push_back(H(HT_CARTA, String(carta_top[k_titulo]), String(carta_top[k_categoria]), 0.0));
	}
	return res;
}

Dictionary NucleoPrensa::foto(const Dictionary &indicadores, const Dictionary &vals) const {
	// = MotorPrensa._foto
	Dictionary e;
	for (const EcoCfg &x : eco) {
		e[x.id] = num(vals.get(x.id, 0.0));
	}
	Dictionary f;
	f[k_apr] = num(indicadores.get(k_aprobacion, 0.0));
	f[k_fiscal] = num(indicadores.get(k_fiscal, 0.0));
	f[k_eco] = e;
	return f;
}

void NucleoPrensa::hechos_foto(std::vector<Hecho> &hechos, const Dictionary &f, const Dictionary &hoy) const {
	// = MotorPrensa._hechos_foto
	if (f.is_empty()) {
		return;
	}
	double d = num(hoy[k_apr]) - num(f[k_apr]);
	if (absf(d) >= aprobacion_cambio_min) {
		hechos.push_back(H(d > 0.0 ? HT_APROBACION_SUBE : HT_APROBACION_BAJA, String("@aprobacion"), s_vacio, snappedf(absf(d), 0.1)));
	}
	Dictionary hoy_eco = hoy[k_eco];
	Dictionary f_eco = f[k_eco];
	bool hay_mejor = false;
	double mejor_d = 0.0;
	Hecho mejor_h;
	for (const EcoCfg &x : eco) { // = las claves de hoy["eco"], en su orden
		if (!f_eco.has(x.id)) {
			continue;
		}
		double v = num(hoy_eco[x.id]);
		double dv = v - num(f_eco[x.id]);
		if (absf(dv) >= x.umbral && (!hay_mejor || absf(dv) > mejor_d)) {
			bool bueno = (dv > 0.0) == x.bueno_si_sube;
			hay_mejor = true;
			mejor_d = absf(dv);
			mejor_h = H(bueno ? HT_ECONOMIA_BUENA : HT_ECONOMIA_MALA, String("@") + String(x.id), s_vacio, snappedf(v, 0.1));
		}
	}
	if (hay_mejor) {
		hechos.push_back(mejor_h);
	}
	double u = sin_caja_umbral;
	if (num(hoy[k_fiscal]) < u && num(f[k_fiscal]) >= u) {
		hechos.push_back(H(HT_SIN_CAJA, String("@sin_caja"), s_vacio, snappedf(num(hoy[k_fiscal]), 0.1)));
	}
}

double NucleoPrensa::postura(int i, const PackedFloat64Array &pv, const PackedFloat64Array &rels) const {
	// = MotorPrensa.postura, con sesgo + afinidad (pv) y relación con el periodista (rels) ya leídos por GDScript.
	double p = pv[i];
	if (medios[i].con_periodista) {
		p += peso_relacion * (rels[i] - relacion_neutra) / relacion_neutra;
	}
	return p;
}

int64_t NucleoPrensa::eleccion(const Medio &md, const std::vector<int> &ti, const std::vector<int> &ci) const {
	// = MotorPrensa.eleccion: peso × interés del medio por el tipo × interés por la categoría (ti, ci: índices de cada hecho).
	int64_t mejor = 0;
	double puntos = -1.0;
	for (size_t k = 0; k < ti.size(); k++) {
		double pts = peso[(size_t)ti[k]] * md.it_tipo[(size_t)ti[k]] * (ci[k] >= 0 ? md.it_cat[(size_t)ci[k]] : 1.0);
		if (pts > puntos) {
			puntos = pts;
			mejor = (int64_t)k;
		}
	}
	return mejor;
}

int NucleoPrensa::tono(const Medio &md, int ti, int ci, double p) const {
	// = MotorPrensa.tono: 1 «favorable», -1 «hostil», 0 «neutral».
	double s = valencia[(size_t)ti] + p + (ci >= 0 ? md.simp[(size_t)ci] : 0.0);
	if (s >= umbral_favorable) {
		return 1;
	}
	if (s <= umbral_hostil) {
		return -1;
	}
	return 0;
}

Dictionary NucleoPrensa::columna(int64_t sem, const Array &hechos, const Array &eds, int64_t semilla, const PackedFloat64Array &pv, const PackedFloat64Array &rels) const {
	// = MotorPrensa._columna (eds = ediciones() antes de agregar la de esta semana)
	int64_t cada = columna_cada;
	if (cada <= 0 || sem % cada != 0) {
		return Dictionary();
	}
	if (con_personaje.empty()) {
		return Dictionary();
	}
	int im = con_personaje[(size_t)((sem / cada) % (int64_t)con_personaje.size())];
	const Medio &md = medios[im];
	std::vector<String> tipos_c;
	std::vector<int64_t> cuenta;
	String tema = "tranquila";
	double mejor = 0.0;
	int64_t desde = eds.size() - cada + 1;
	if (desde < 0) {
		desde = 0;
	}
	auto contar = [&](const Array &lista) {
		for (int64_t i = 0; i < lista.size(); i++) {
			const Dictionary h = lista[i];
			String t = h[k_tipo];
			if (t == s_tranquila) {
				continue;
			}
			size_t j = 0;
			while (j < tipos_c.size() && tipos_c[j] != t) {
				j++;
			}
			if (j == tipos_c.size()) {
				tipos_c.push_back(t);
				cuenta.push_back(0);
			}
			cuenta[j] += 1;
			double pts = (double)cuenta[j] * peso_de(t);
			if (pts > mejor) {
				mejor = pts;
				tema = t;
			}
		}
	};
	contar(hechos);
	for (int64_t e = desde; e < eds.size(); e++) {
		const Dictionary ed = eds[e];
		contar(ed[k_hechos]);
	}
	double p = postura(im, pv, rels);
	double u = columna_umbral;
	Dictionary c;
	c[k_medio] = String(md.id);
	c[k_autor] = md.personaje;
	c[k_tema] = tema;
	c[k_tono] = String(p >= u ? "favorable" : (p <= -u ? "hostil" : "neutral"));
	int64_t h = fnv32_mas_int(FNV_BASE, semilla); // = Huella.fnv32("%d:%d:columna" % [semilla, sem])
	h = fnv32_mas_txt(h, ":");
	h = fnv32_mas_int(h, sem);
	h = fnv32_mas_txt(h, ":columna");
	c[k_h] = h;
	return c;
}

double NucleoPrensa::amanecer(const Dictionary &st_c, const Array &reg, int64_t sem, int64_t turno, int64_t ciclo, int64_t semilla,
		const Dictionary &indicadores, const Dictionary &vals, const PackedFloat64Array &pv, const PackedFloat64Array &rels, const Array &catalogos) {
	// = MotorPrensa.amanecer desde «var reg_n» hasta _influir (GDScript ya comprobó que hay prensa y que la edición de esta semana no
	// salió). Devuelve la resta de aprobación de la prensa hostil (> 0) para que GDScript la aplique con fx.sumar_ind; 0 si no hay.
	ERR_FAIL_COND_V(!listo, 0.0);
	Dictionary st = st_c;
	int64_t reg_n = reg.size();
	if ((int64_t)st[k_cursor] > reg_n) {
		st[k_cursor] = (int64_t)0;
	}
	Dictionary cats;
	std::vector<Hecho> hechos;
	Dictionary f = foto(indicadores, vals);
	if ((int64_t)st[k_ciclo] != ciclo) {
		st[k_ciclo] = ciclo;
		st[k_cats] = Array();
		hechos.push_back(H(HT_ASUME, String("@asume"), s_vacio, 0.0));
	} else {
		hechos = leer(reg, (int64_t)st[k_cursor], cats, catalogos[0], catalogos[1], catalogos[2], catalogos[3], catalogos[4]);
		hechos_foto(hechos, st[k_foto], f);
	}
	st[k_cursor] = reg_n;
	Array lc = st[k_cats];
	lc.append(cats);
	while (lc.size() > temas_semanas_cartas) {
		lc.pop_front();
	}
	Array eds = st[k_ediciones];
	// = MotorPrensa._edicion: los k hechos de más peso (a igual peso, en el orden de llegada)
	std::vector<const Hecho *> sel;
	std::vector<double> ws;
	size_t k = (size_t)(hechos_por_edicion > 0 ? hechos_por_edicion : 0);
	for (const Hecho &h : hechos) {
		double w = peso[(size_t)idx_ht[(size_t)h.ht]];
		size_t j = sel.size();
		while (j > 0 && ws[j - 1] < w) {
			j--;
		}
		if (j >= k) {
			continue;
		}
		sel.insert(sel.begin() + (long)j, &h);
		ws.insert(ws.begin() + (long)j, w);
		if (sel.size() > k) {
			sel.resize(k);
			ws.resize(k);
		}
	}
	Hecho tranquila;
	if (sel.empty()) {
		tranquila = H(HT_TRANQUILA, String("@tranquila"), s_vacio, 0.0);
		sel.push_back(&tranquila);
	}
	Array top;
	std::vector<int> ti(sel.size()), ci(sel.size());
	for (size_t i = 0; i < sel.size(); i++) {
		top.append(dict_de(*sel[i]));
		ti[i] = idx_ht[(size_t)sel[i]->ht];
		ci[i] = (int)(int64_t)cat_idx.get(sel[i]->cat, -1);
	}
	Dictionary posturas;
	std::vector<double> ps(medios.size());
	for (size_t i = 0; i < medios.size(); i++) {
		ps[i] = snappedf(postura((int)i, pv, rels), 0.01);
		posturas[medios[i].id] = ps[i];
	}
	Dictionary ed;
	ed[k_semana] = sem;
	ed[k_turno] = turno;
	ed[k_ciclo] = ciclo;
	ed[k_hechos] = top;
	ed[k_posturas] = posturas;
	ed[k_columna] = columna(sem, top, eds, semilla, pv, rels);
	ed[k_efecto] = 0.0;
	eds.append(ed);
	while (eds.size() > historial_ediciones) {
		eds.pop_front();
	}
	// = MotorPrensa._influir
	double total = 0.0;
	for (size_t i = 0; i < medios.size(); i++) {
		const Medio &md = medios[i];
		double p = ps[i];
		if (p > inf_umbral_postura) {
			continue;
		}
		if (md.con_periodista && rels[(int64_t)i] >= inf_umbral_relacion) {
			continue;
		}
		size_t e = (size_t)eleccion(md, ti, ci);
		if (valencia[(size_t)ti[e]] < 0.0 && tono(md, ti[e], ci[e], p) == -1) {
			total += inf_por_titular * md.alcance;
		}
	}
	total = minf(total, inf_tope);
	if (total > 0.0) {
		ed[k_efecto] = -snappedf(total, 0.01);
	}
	st[k_foto] = f;
	return total > 0.0 ? total : 0.0;
}

void NucleoPrensa::publicar(const Dictionary &extra_c, const Dictionary &st, const Dictionary &vals, double apr, int64_t sem, int64_t turno, int64_t semilla) {
	// = Encuestadoras.publicar (con reales() y _ruidos() en línea).
	ERR_FAIL_COND(!listo);
	Dictionary extra = extra_c;
	bool hay_rt = false;
	std::vector<double> rt;
	int64_t pre = 0;
	for (const Encuestadora &enc : encuestadoras) {
		if (posmod(sem + enc.desfase, enc.cadencia > 1 ? enc.cadencia : 1) != 0) {
			continue;
		}
		if (!hay_rt) { // = reales()
			hay_rt = true;
			Array lc = st.get(k_cats, Array());
			rt.resize(temas.size());
			for (size_t t = 0; t < temas.size(); t++) {
				const Tema &tm = temas[t];
				int64_t n = 0;
				for (int64_t i = 0; i < lc.size(); i++) {
					const Dictionary cs = lc[i];
					n += (int64_t)cs.get(tm.cat, 0);
				}
				double desvio = 0.0;
				for (const IndTema &x : tm.inds) {
					desvio += x.peso * (num(vals.get(x.id, 0.0)) - x.ini);
				}
				rt[t] = clampf(apr + tm.sesgo + clampf(desvio, -temas_tope, temas_tope) + minf(temas_tope_cartas, temas_bono_carta * (double)n), 0.0, 100.0);
			}
			pre = fnv32_mas_int(FNV_BASE, semilla); // = Huella.fnv32("%d:" % semilla)
			pre = fnv32_mas_txt(pre, ":");
		}
		if (!extra.has(k_encuestas_prensa)) {
			extra[k_encuestas_prensa] = Array();
		}
		// = _ruidos(_base(sem, enc), n): errores entre -1 y 1 de los bits del hash
		int64_t h = fnv32_mas_int(pre, sem);
		h = fnv32_mas_txt(h, ":");
		h = fnv32_mas(h, enc.id);
		h = fnv32_mas_txt(h, ":encuesta");
		size_t n = rt.size() + 1;
		std::vector<double> rs;
		rs.reserve(n + 2);
		while (rs.size() < n) {
			for (int j = 0; j < 3; j++) {
				if (rs.size() < n) {
					rs.push_back((double)((h >> (j * 10)) & 1023) / 1023.0 * 2.0 - 1.0);
				}
			}
			h = fnv32_mas_txt(h, "+");
		}
		Dictionary tms;
		for (size_t t = 0; t < temas.size(); t++) {
			tms[temas[t].id] = snappedf(clampf(rt[t] + enc.casa + rs[t + 1] * enc.ruido, 0.0, 100.0), 0.1);
		}
		Dictionary x;
		x[k_enc] = enc.id;
		x[k_semana] = sem;
		x[k_turno] = turno;
		x[k_aprob] = snappedf(clampf(apr + enc.casa + rs[0] * enc.ruido, 0.0, 100.0), 0.1);
		x[k_real] = snappedf(apr, 0.1);
		x[k_temas] = tms;
		Array lista = extra[k_encuestas_prensa];
		lista.append(x);
	}
	if (extra.has(k_encuestas_prensa)) {
		Array lista = extra[k_encuestas_prensa];
		while (lista.size() > historial_encuestas) {
			lista.pop_front();
		}
	}
}
