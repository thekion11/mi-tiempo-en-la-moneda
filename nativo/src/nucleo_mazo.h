// Mazo y mano en C++ (ruta nativa de MotorMazo: robar, refiltrar_mano y descartar_fin_semana, con la disponibilidad de
// DisponibilidadMazo): mismo resultado que la ruta GDScript (sim/motor_mazo.gd, sim/disponibilidad_mazo.gd). Tercer núcleo
// portado con el patrón de docs/NATIVO.md: los índices del catálogo (IndicesCartas) se compilan una vez a vectores, el id de cada
// carta se busca en una tabla propia (sin hashear la clave en el motor) y lo que depende de otros módulos (categorías del
// gabinete, año de mandato, cartas sueltas, reponer el mazo con el RNG de la partida, empresas, costo fiscal) se pide al objeto de
// GDScript `cb` (sim/mazo_nativo.gd), que llama a las mismas funciones que la ruta GDScript.
#pragma once

#include <string>
#include <unordered_map>
#include <vector>

#include <godot_cpp/classes/object.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/string_name.hpp>
#include <godot_cpp/variant/variant.hpp>

namespace godot {

class NucleoMazo : public RefCounted {
	GDCLASS(NucleoMazo, RefCounted)

	// Lo que una llamada lee del estado (solo si lo necesita) y el objeto de GDScript que responde lo que vive en otros módulos.
	struct Ctx {
		Object *e = nullptr;
		Object *cb = nullptr;
		bool rara_lista = false; // eventos, metas y fiscal leídos (= _dest de DisponibilidadMazo)
		Dictionary eventos, metas;
		double fiscal = 0.0;
		bool oc_lista = false; // prefijo «semilla:ciclo:turno:» del sorteo sin caja ya pasado por el FNV
		int64_t oc_h = 0;
	};

	bool listo = false;
	// Índices del catálogo (IndicesCartas), por posición v de los arreglos d_*
	std::vector<Dictionary> dcart;
	struct PorPuntero { // carta del catálogo (por la identidad de su diccionario) -> posición de su id en la tabla
		int32_t v = -1; // = buscar(carta["id"])
		bool propia = false; // dcart[v] es esta misma carta (= is_same): su disponibilidad es la precalculada
	};
	std::unordered_map<const void *, PorPuntero> pv;
	std::vector<int32_t> dk, drara;
	std::vector<uint8_t> esr; // IndicesCartas.es_real del id de esa posición
	std::vector<uint8_t> crea; // leyes › empresas_estado › propiedad › cartas_crean tiene el id
	std::vector<int8_t> gasto; // caché de «es gasto» del sorteo sin caja (-1 sin calcular)
	std::vector<std::string> idb; // bytes UTF-8 de «id:sin_caja»
	std::vector<int32_t> kcat, kdesde, khasta;
	std::vector<uint8_t> dmarca;
	std::vector<String> dev, dmeta;
	std::vector<double> dfmin;
	std::vector<String> cats;
	// Tabla id -> v (direccionamiento abierto sobre FNV de los char32 del id)
	std::vector<std::u32string> tid;
	std::vector<int32_t> tslot;
	uint64_t tmask = 0;
	Dictionary por_id, crean, lm_d;
	// Reponer el mazo (= MotorMazo._reponer y MotorCartas.reales_para_mazo): cartas diseñadas y reales de IndicesCartas
	bool rp_ok = false; // todo compilado; si no, se repone en GDScript (cb.reponer)
	std::vector<int32_t> nr_v, nr_dv; // diseñadas: posición de su id en la tabla y en d_* (-1 si la carta no es la de esa posición)
	std::vector<String> nr_id;
	std::vector<Dictionary> nr_c;
	std::vector<int32_t> r_v, r_dv, r_cat, r_co; // reales: id en la tabla, posición en d_*, categoría (en r_cats) y su índice en cats
	std::vector<uint8_t> r_cond;
	std::vector<String> r_id, r_cats;
	std::vector<Dictionary> r_c;
	std::vector<uint8_t> rp_pres, rp_ej, rp_vis, rp_res; // por posición de la tabla (presentes, ejecutadas) y por carta real
	// leyes › mano
	int64_t rec_k = 0, min_dis = 0, tamano = 0, desc_k = 0;
	bool hay_sc = false;
	double sc_min = 0.0, sc_prob = 0.0, sc_umbral = 0.0;
	// Cachés de disponibilidad (= _km, _co, _dfirma, _detapa, _dopo, _dturno, _ddpt, _danio de DisponibilidadMazo)
	std::vector<uint8_t> km, co;
	bool disp_inval = true;
	int64_t dfirma = 0, dturno = -1, ddpt = -1, danio = 0;
	String detapa;
	bool dopo = false;

	StringName sn_mano, sn_mazo, sn_descarte, sn_ejec, sn_extra, sn_ind, sn_eventos, sn_metas, sn_gabinete, sn_etapa, sn_turno, sn_dpt;
	StringName sn_dias_carrera, sn_semilla, sn_ciclo;
	StringName sn_circula, sn_anio, sn_disponible, sn_es_real, sn_reponer, sn_repetida, sn_gasto, sn_rng, sn_randi_range, sn_pid;
	Variant k_id, k_mano_rec, k_sem, k_fiscal, k_vacio_dict, k_reales_en_mazo, k_efectos, k_ind, k_delta;
	String s_gobierno, s_oposicion, s_sem, s_fiscal;

	int buscar(const String &id) const;
	const PorPuntero *de_carta(const Dictionary &carta) const;
	uint64_t ult_e = 0; // estado (instancia) de la última llamada
	void de_motor(Ctx &c);
	void preparar(Ctx &c);
	uint8_t clase(Ctx &c, int k);
	bool rara(Ctx &c, int r);
	bool disp_v(Ctx &c, int v);
	bool disp(Ctx &c, const Dictionary &carta);
	bool es_real(Ctx &c, const Dictionary &carta);
	int gasto_de(const Dictionary &carta) const;
	bool omitir_caja(Ctx &c, const Dictionary &carta, const String &id, int v);
	int64_t robar_interno(Ctx &c, int64_t n, int64_t n_catalogo);
	void completar(Ctx &c, int64_t n_dis, int64_t minimo);
	void configurar_reponer(Object *ix);
	bool reponer(Ctx &c);
	bool circula_real(Ctx &c, int i);
	bool disp_real(Ctx &c, int i);

protected:
	static void _bind_methods();

public:
	NucleoMazo();
	int64_t version() const;
	bool configurar(Object *ix, const Dictionary &p_por_id, const Dictionary &lm, const Dictionary &sc, const Dictionary &p_crean);
	void usar(Object *e, const Dictionary &p_por_id);
	Array incorporar(Object *e, Object *cb, const Array &ids);
	Variant por_hecho(Object *e, Object *cb, const PackedByteArray &ok);
	int64_t robar(Object *e, Object *cb, int64_t n, int64_t n_catalogo);
	int64_t refiltrar(Object *e, Object *cb, int64_t n_catalogo);
	void descartar(Object *e);
	bool disponible(Object *e, Object *cb, const Dictionary &carta);
};

} // namespace godot
