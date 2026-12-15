// Tensiones con los vecinos en C++ (ruta nativa del recorrido semanal de MotorExterior.amanecer, sim/motor_exterior.gd): mismo resultado
// bit a bit. Cuarto núcleo portado con el patrón de docs/NATIVO.md: base de cada vecino, deriva, niveles y su costo se compilan una vez en
// configurar(); cada semana un solo cruce mueve las tensiones hacia su base (corrida por el líder vigente) y devuelve lo que cuestan
// (capital e inversión). Aplicarlo, las decisiones vencidas y los tratados siguen en GDScript.
#pragma once

#include <vector>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/variant.hpp>

namespace godot {

class NucleoExterior : public RefCounted {
	GDCLASS(NucleoExterior, RefCounted)

	bool listo = false;
	Dictionary base_de; // iso -> tensión base de los datos (double)
	double deriva = 0.0, base_afin = 0.0, base_distante = 0.0;
	std::vector<double> desde, cap_nivel, inv_nivel; // niveles en el orden de los datos, con su costo (efectos_nivel)
	double cap_calma = 0.0, inv_calma = 0.0; // ningún nivel alcanzado: «calma»
	Variant k_afin, k_distante;

protected:
	static void _bind_methods();

public:
	NucleoExterior();
	int64_t version() const;
	bool configurar(const Dictionary &cfg);
	PackedFloat64Array tensiones(Dictionary ten, const Dictionary &lc, int64_t hoy);
};

} // namespace godot
