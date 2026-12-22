// Prensa y encuestas en C++ (ruta nativa de sim/motor_prensa.gd, sim/hechos_prensa.gd y sim/encuestadoras.gd). Mismo resultado
// bit a bit que la ruta GDScript: mismo orden de operaciones en double, mismos hashes, mismos diccionarios (claves, tipos y orden).
// La configuración (leyes.json › prensa) se compila una vez a estructuras de C++; el estado sigue viviendo en los diccionarios de
// estado.extra (se guarda y se hashea como siempre). Ver docs/NATIVO.md.
#pragma once

#include <vector>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/variant.hpp>

namespace godot {

class NucleoPrensa : public RefCounted {
	GDCLASS(NucleoPrensa, RefCounted)

	struct Medio {
		Variant id; // String del id (clave de posturas)
		String personaje;
		bool con_periodista = false;
		double alcance = 1.0;
		Dictionary interes; // tipo -> multiplicador
		Dictionary interes_cat; // categoría -> multiplicador («cat:» quitado)
		Dictionary simpatias; // categoría -> simpatía
		std::vector<double> it_tipo; // interés por índice de tipo de hecho
		std::vector<double> it_cat, simp; // interés y simpatía por índice de categoría
	};
	struct Encuestadora {
		String id;
		int64_t desfase = 0;
		int64_t cadencia = 1;
		double casa = 0.0;
		double ruido = 0.0;
	};
	struct IndTema {
		Variant id;
		double peso = 0.0;
		double ini = 0.0;
	};
	struct Tema {
		Variant id;
		double sesgo = 0.0;
		Variant cat;
		std::vector<IndTema> inds;
	};
	struct EcoCfg {
		Variant id;
		double umbral = 0.0;
		bool bueno_si_sube = true;
	};

	struct Hecho { // = {tipo, ref, cat, cifra} de HechosPrensa._hecho
		int ht = 0; // TipoHecho
		Variant ref;
		Variant cat;
		double cifra = 0.0;
	};

	bool listo = false;
	std::vector<String> nombre_ht; // TipoHecho -> nombre
	std::vector<int> idx_ht; // TipoHecho -> índice en peso/valencia
	// leyes.json › prensa, compilada
	std::vector<Medio> medios;
	std::vector<int> con_personaje; // índices de medios con periodista (columna)
	std::vector<Encuestadora> encuestadoras;
	std::vector<Tema> temas;
	std::vector<EcoCfg> eco; // solo los indicadores que existen (economia.tiene), en el orden de la sección
	Dictionary tipo_idx; // tipo de hecho -> índice en peso/valencia
	Dictionary cat_idx; // categoría que algún medio menciona -> índice en it_cat/simp
	std::vector<double> peso, valencia;
	Dictionary tipos_noticia; // tipos de acción que pueden ser noticia (HechosPrensa._TIPOS)
	Dictionary mociones; // id -> título (la primera con ese id)
	Dictionary tratados; // id -> {nombre}
	double umbral_favorable = 0, umbral_hostil = 0, peso_relacion = 0, relacion_neutra = 50, aprobacion_cambio_min = 0, sin_caja_umbral = 0;
	double umbral_evento = 0, columna_umbral = 0, inf_umbral_postura = 0, inf_umbral_relacion = 0, inf_por_titular = 0, inf_tope = 0;
	double temas_tope = 0, temas_bono_carta = 0, temas_tope_cartas = 0;
	int64_t historial_ediciones = 0, hechos_por_edicion = 0, columna_cada = 0, temas_semanas_cartas = 0, historial_encuestas = 0;

	// claves de diccionario (Variant String, creadas una vez)
	Variant k_tipo, k_ref, k_cat, k_cifra, k_etapa, k_detalle, k_gobierno, k_id, k_costo, k_categoria, k_titulo, k_carta, k_aprobada;
	Variant k_resultado, k_mocion, k_ministro, k_cartera, k_alias, k_nuevo, k_entra, k_nombre, k_aplicado, k_votacion, k_efectos_base;
	Variant k_ind, k_delta, k_evento, k_mal, k_exito, k_pais, k_dir, k_cursor, k_ciclo, k_foto, k_cats, k_ediciones, k_apr, k_fiscal;
	Variant k_eco, k_semana, k_turno, k_hechos, k_posturas, k_columna, k_efecto, k_medio, k_autor, k_tema, k_tono, k_h, k_aprobacion;
	Variant k_enc, k_aprob, k_real, k_temas, k_encuestas_prensa, k_cohesion, k_capital, k_prensa;
	Variant s_vacio;
	String s_tranquila;

	Hecho H(int ht, const Variant &ref, const Variant &cat, double cifra) const;
	Dictionary dict_de(const Hecho &h) const;
	double peso_de(const Variant &tipo) const;
	double valencia_de(const Variant &tipo) const;
	std::vector<Hecho> leer(const Array &reg, int64_t desde, Dictionary &cats, const Dictionary &cartas, const Dictionary &ministros, const Dictionary &partidos,
			const Dictionary &eventos, const Dictionary &paises) const;
	String ministro(const Dictionary &ministros, const Variant &id) const;
	int ht_de(const String &nombre) const; // TipoHecho de un nombre («crisis» -> HT_CRISIS), -1 si no existe
	int tipo_evento(const Dictionary &evt) const;
	Dictionary foto(const Dictionary &indicadores, const Dictionary &vals) const;
	void hechos_foto(std::vector<Hecho> &hechos, const Dictionary &f, const Dictionary &hoy) const;
	int64_t eleccion(const Medio &md, const std::vector<int> &ti, const std::vector<int> &ci) const;
	int tono(const Medio &md, int ti, int ci, double p) const;
	Dictionary columna(int64_t sem, const Array &hechos, const Array &eds, int64_t semilla, const PackedFloat64Array &pv, const PackedFloat64Array &rels) const;
	double postura(int i, const PackedFloat64Array &pv, const PackedFloat64Array &rels) const;
	static double num(const Variant &v);

protected:
	static void _bind_methods();

public:
	NucleoPrensa();
	int64_t version() const;
	bool configurar(const Dictionary &cfg, const Array &eco_ids, const Dictionary &ini_indicadores, const Dictionary &p_tratados);
	double amanecer(const Dictionary &st, const Array &reg, int64_t sem, int64_t turno, int64_t ciclo, int64_t semilla, const Dictionary &indicadores,
			const Dictionary &vals, const PackedFloat64Array &pv, const PackedFloat64Array &rels, const Array &catalogos);
	void publicar(const Dictionary &extra, const Dictionary &st, const Dictionary &vals, double apr, int64_t sem, int64_t turno, int64_t semilla);
	static int64_t fnv32_mas(int64_t h, const String &texto);
	static double snapped(double x, double paso);
};

} // namespace godot
