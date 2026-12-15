// Paso semanal de los indicadores económicos en C++ (ruta nativa de MotorEconomia.amanecer, sim/motor_economia.gd): mismo resultado bit a
// bit. Tercer núcleo portado con el patrón de docs/NATIVO.md: las tablas del paso (media, reversión, ruido, topes, enlaces y pesos) se compilan
// una vez en configurar(); cada semana hay un solo cruce, que escribe los valores, la serie y el acumulado en los diccionarios del estado y
// devuelve lo que hay que aplicar a la aprobación y a la caja (eso sigue en GDScript: fx.delta_aprobacion y fx.sumar_ind).
#pragma once

#include <vector>

#include <godot_cpp/classes/random_number_generator.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/variant.hpp>

namespace godot {

class NucleoEconomia : public RefCounted {
	GDCLASS(NucleoEconomia, RefCounted)

	bool listo = false;
	std::vector<Variant> ids; // = MotorEconomia._ids (claves String, en el orden de los datos; puede repetir)
	std::vector<double> media, rev, ruido, mn, mx, p_apr, p_fis, en_w;
	std::vector<int> nz_apr, nz_fis, en_de, en_a;
	int64_t semanas_informe = 0, puntos_serie = 0, cada_semanas = 1;
	double tope_apr = 0.0, tope_fis = 0.0;
	// recaudacion_semanal (§DT-5)
	double r_frac = 0.0, r_pc = 0.0, r_pcons = 0.0, r_amin = 0.0, r_amax = 0.0, r_tope = 0.0, media_crec = 0.0, media_cons = 0.0;
	Ref<RandomNumberGenerator> az; // = MotorEconomia._azar (el mismo generador de Godot: mismos números)
	int64_t pre_sem = 0, pre_h = -1;

	Variant k_semana, k_valores, k_serie, k_acum, k_leyes_fiscales, k_crecimiento, k_consumo;

	double recaudacion(const Dictionary &eco, const Dictionary &v) const;

protected:
	static void _bind_methods();

public:
	NucleoEconomia();
	int64_t version() const;
	bool configurar(const Dictionary &cfg);
	PackedFloat64Array amanecer(Dictionary eco, Dictionary v, int64_t semilla, bool gobierno);
};

} // namespace godot
