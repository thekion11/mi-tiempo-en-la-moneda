// Tendencia del día de las redes en C++ (ruta nativa de TendenciaRedes.semana, sim/tendencia_redes.gd): mismo resultado bit a bit.
// Desde la versión 2 también elige el muro de la semana (MotorRedes._elegir, sim/motor_redes.gd).
// Segundo núcleo portado con el patrón de docs/NATIVO.md: configuración compilada una vez, recorrido del registro sin diccionarios
// intermedios (el candidato es un struct) y un solo diccionario al final, con las claves en el mismo orden que la ruta GDScript.
#pragma once

#include <vector>

#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_byte_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/variant.hpp>

namespace godot {

class NucleoTendencia : public RefCounted {
	GDCLASS(NucleoTendencia, RefCounted)

	struct Candidato { // = el diccionario de TendenciaRedes._candidato: {tipo, ref[, cat | reg | iso]}
		int tipo = -1; // índice en NOMBRE_TT
		String ref;
		int extra = -1; // 0 cat, 1 iso, 2 reg; -1 sin clave extra
		String valor_extra;
	};

	bool listo = false;
	std::vector<double> peso_tt; // peso de cada tipo de tendencia (leyes.json › redes › tendencia › tipos)
	Dictionary codigo_accion; // tipo de acción del registro -> código (TendenciaRedes._CAND)
	Dictionary nombre_region; // id -> nombre (el primero del catálogo con ese id)
	double prob_bulo = 0.0, umbral_evento = 0.0;

	Variant k_tipo, k_etapa, k_detalle, k_gobierno, k_id, k_mal, k_efectos, k_ind, k_delta, k_aprobacion, k_titulo, k_categoria;
	Variant k_ministro, k_cartera, k_evento, k_carta, k_aprobada, k_nombre, k_region, k_iso, k_aplicado, k_votacion, k_efectos_base;
	Variant k_cohesion, k_capital, k_ref, k_cat, k_reg, k_h, k_a, k_s, k_cur, k_t, k_r, s_vacio;

	static double num(const Variant &v);
	bool impopular(const Dictionary &cartas, const Variant &cid, double &suma) const;
	bool candidato(int cod, const Dictionary &d, const Array &catalogos, Candidato &c) const;
	bool es_crisis(const Dictionary &evt) const;

protected:
	static void _bind_methods();

public:
	NucleoTendencia();
	int64_t version() const;
	bool configurar(const Dictionary &cfg, const Dictionary &catalogo_leyes, const Array &regiones);
	void semana(const Dictionary &s, const Array &reg, int64_t cur, int64_t sem, int64_t semilla, double apr, const Dictionary &imp, const Array &catalogos);
	Variant elegir_muro(const Array &grupo, const Dictionary &f, const Dictionary &rec, int64_t sem, int64_t n, const Array &autores, const Array &gemelos, Object *azar) const;
};

} // namespace godot
