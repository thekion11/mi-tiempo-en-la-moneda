// Aprobación regional en C++ (ruta nativa de los recorridos por región de Regiones.aplicar_delta y Regiones.revertir,
// sim/regiones.gd): el cambio de aprobación más llamado de la simulación (cada efecto de carta, evento o decisión que mueve la
// aprobación). Mismo resultado bit a bit: las mismas operaciones en double y en el mismo orden (docs/NATIVO.md). El estado sigue en
// Regiones (arreglos _a, _w, _p y piso_frenado): cada llamada recibe los arreglos y devuelve el nuevo arreglo de aprobación con tres
// cifras al final (suma ponderada, si alguna región quedó bajo la cota de los pisos, y piso_frenado acumulado en el mismo orden).
#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>

namespace godot {

class NucleoRegiones : public RefCounted {
	GDCLASS(NucleoRegiones, RefCounted)

protected:
	static void _bind_methods();

public:
	int64_t version() const;
	PackedFloat64Array delta(const PackedFloat64Array &a, const PackedFloat64Array &w, const PackedFloat64Array &p, double d, int64_t ir,
			double derrame, double cota, bool antes, double frenado) const;
	PackedFloat64Array pisos(const PackedFloat64Array &a, const PackedFloat64Array &w, const PackedFloat64Array &p, bool baja, double frenado) const;
	PackedFloat64Array revertir(const PackedFloat64Array &a, const PackedFloat64Array &w, const PackedFloat64Array &p, const PackedFloat64Array &sg,
			double ancla, double tasa, double cota, bool antes, double frenado) const;
	PackedFloat64Array pisos_revertir(const PackedFloat64Array &nv, const PackedFloat64Array &a, const PackedFloat64Array &w,
			const PackedFloat64Array &p, double frenado) const;
};

} // namespace godot
