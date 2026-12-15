// Mazo y mano en C++ (ruta nativa de MotorMazo: robar, refiltrar_mano y descartar_fin_semana, con la disponibilidad de
// DisponibilidadMazo): mismo resultado que la ruta GDScript (sim/motor_mazo.gd, sim/disponibilidad_mazo.gd). Tercer núcleo
// portado con el patrón de docs/NATIVO.md: los índices del catálogo (IndicesCartas) se compilan una vez a vectores, el id de cada
// carta se busca en una tabla propia (sin hashear la clave en el motor) y lo que depende de otros módulos (categorías del
// gabinete, año de mandato, cartas sueltas, reponer el mazo con el RNG de la partida, empresas, costo fiscal) se pide al objeto de
// GDScript `cb` (sim/mazo_nativo.gd), que llama a las mismas funciones que la ruta GDScript.
#pragma once

#include <string>
#include <vector>

#include <godot_cpp/classes/object.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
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
	Dictionary por_id, crean;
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
	StringName sn_circula, sn_anio, sn_disponible, sn_es_real, sn_reponer, sn_repetida, sn_gasto;
	Variant k_id, k_mano_rec, k_sem, k_fiscal, k_vacio_dict;
	String s_gobierno, s_oposicion, s_sem;

	int buscar(const String &id) const;
	void preparar(Ctx &c);
	uint8_t clase(Ctx &c, int k);
	bool rara(Ctx &c, int r);
	bool disp_v(Ctx &c, int v);
	bool disp(Ctx &c, const Dictionary &carta);
	bool es_real(Ctx &c, const Dictionary &carta);
	bool omitir_caja(Ctx &c, const Dictionary &carta, const String &id, int v);
	int64_t robar_interno(Ctx &c, int64_t n, int64_t n_catalogo);
	void completar(Ctx &c, int64_t n_dis, int64_t minimo);

protected:
	static void _bind_methods();

public:
	NucleoMazo();
	int64_t version() const;
	bool configurar(Object *ix, const Dictionary &p_por_id, const Dictionary &lm, const Dictionary &sc, const Dictionary &p_crean);
	int64_t robar(Object *e, Object *cb, int64_t n, int64_t n_catalogo);
	int64_t refiltrar(Object *e, Object *cb, int64_t n_catalogo);
	void descartar(Object *e);
	bool disponible(Object *e, Object *cb, const Dictionary &carta);
};

} // namespace godot
