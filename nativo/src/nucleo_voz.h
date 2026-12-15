// Voces regionales en C++ (ruta nativa del pase de VozRegional: sim/voz_regional.gd › _pase desde las cartas nuevas hasta la deriva de
// cada autoridad, con VozBases.calcular, y las cuentas de _efectos). Mismo resultado bit a bit. Patrón de docs/NATIVO.md: los datos fijos
// de cada puesto (ideología, partido, sensibilidad), el perfil productivo de las cartas y la sección leyes.json › regiones_voz se compilan
// una vez; las cartas nuevas se leen por las posiciones del índice del registro (IndiceRegistro). Lo que toca otros módulos (relevo,
// obras, aprobación regional, cohesión, delegados, declaraciones) sigue en GDScript.
#pragma once

#include <vector>

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/variant.hpp>

namespace godot {

class NucleoVoz : public RefCounted {
	GDCLASS(NucleoVoz, RefCounted)

	struct Perfil { // = VozRegional._perfil[carta]: [signo, regiones con un sector tocado]
		int64_t signo = 0;
		std::vector<int> regiones;
	};

	bool listo = false;
	int n = 0; // regiones
	int na = 1; // alcaldes por región (arreglos por puesto)
	std::vector<int> nalc; // alcaldes de cada región
	std::vector<double> g_eco, g_inst, g_sens, a_eco, a_inst, a_sens;
	std::vector<String> g_pid, a_pid;
	PackedStringArray ids;
	Dictionary idx; // región -> índice
	Dictionary cod_perfil; // carta -> índice en perfiles
	std::vector<Perfil> perfiles;
	Variant gira; // regiones_voz › gira_carta
	double t_gira = 0, t_carta = 0, t_desc = 0, t_golpe = 0, t_favor = 0, t_tope_desc = 0, t_alc = 0, t_tope_c = 0, t_abandono = 0;
	int64_t t_aband_sem = 0;
	double r_der = 0, r_base = 0, r_dmax = 0, r_afk = 0, r_aliado = 0;
	double e_ka = 0, e_pa = 0, e_amin = 0, e_coopk = 0, e_coopmin = 0, e_cohk = 0, e_cohtope = 0;

	Variant k_etapa, k_gobierno, k_detalle, k_id, k_region, k_categoria, k_ult, k_cur, k_g, k_a, k_gi, s_vacio, s_desc;

	static bool aliado(const String &pid, const Dictionary &coalicion, const String &base);

protected:
	static void _bind_methods();

public:
	NucleoVoz();
	int64_t version() const;
	bool configurar(const Dictionary &cfg, const Array &fijos, const PackedInt32Array &nalc, const PackedStringArray &ids, const Dictionary &idx,
			const Dictionary &perfil);
	PackedFloat64Array bases(const Array &gi, double pe, double pin, const Dictionary &coalicion, const String &partido_base) const;
	void trato(const Dictionary &s, const Array &reg, const Array &pc, int64_t k0, int64_t ahora, const PackedFloat64Array &d0, const Dictionary &cartas,
			double pe, double pin, const Dictionary &coalicion, const String &partido_base);
	Array efectos(const Dictionary &s, const Dictionary &coalicion, const String &partido_base) const;
};

} // namespace godot
