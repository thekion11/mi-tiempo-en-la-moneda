// Eventos de la semana en C++ (rutas nativas de MotorEventos, RitmoEventos y AgendasElenco): mismo resultado bit a bit.
// Lo que más pesaba en el perfil del paso de eventos y es cálculo puro: el avance semanal de las agendas del elenco
// (AgendasElenco._avanzar, ~86 agendas cada semana), las cuentas del cupo compartido (fichas, silencio, probabilidad y orden de las
// fuentes, RitmoEventos.cupo/_orden), el recorrido de los eventos programados de la semana y el vencimiento de lo pendiente
// (MotorEventos.procesar_semana/_cumplir_pendientes). Aplicar eventos, sortear con el RNG de la partida y llamar a otros módulos
// sigue en GDScript (docs/NATIVO.md, patrón de puerto).
#pragma once

#include <vector>

#include <godot_cpp/classes/object.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/string_name.hpp>
#include <godot_cpp/variant/variant.hpp>

namespace godot {

class NucleoEventos : public RefCounted {
	GDCLASS(NucleoEventos, RefCounted)

	// ---- agendas del elenco (tablas de AgendasElenco._tablas, en el mismo orden)
	bool ag_listo = false;
	std::vector<Variant> ag_ev; // id de evento de cada agenda (String)
	std::vector<double> ag_af; // avance del tipo × factor del personaje
	std::vector<int> ag_tipo; // índice del tipo
	std::vector<Variant> ag_rel; // actor «el_<pid>»
	std::vector<Variant> ag_pid; // personaje de cada agenda
	std::vector<uint8_t> ag_emp; // 1 si su tipo es de «empuje»
	std::vector<std::vector<int>> ag_mismo_pid; // agendas del mismo personaje (= AgendasElenco._t_de_pid[pid])
	std::vector<int> c_desde; // condiciones del tipo k: de c_desde[k] a c_desde[k + 1]
	std::vector<uint8_t> c_eco; // 1: indicador económico; 0: indicador del estado
	std::vector<Variant> c_clave;
	std::vector<double> c_bajo, c_alto, c_mult;
	bool ag_crece = true;
	int64_t ag_tope = 0, ag_ini_max = 1;
	double r_bajo = 0.0, r_alto = 0.0, m_bajo = 1.0, m_alto = 1.0;
	std::vector<int> c_slot; // indicador (estado o economía) que lee cada condición: los repetidos entre tipos se leen una vez por semana
	std::vector<uint8_t> s_eco; // por indicador distinto: 1 económico, 0 del estado
	std::vector<Variant> s_clave;
	std::vector<double> s_val; // su valor en la semana en curso
	std::vector<int64_t> s_gen; // semana (contador de llamadas) en que se leyó
	std::vector<int> vivas; // = AgendasElenco._vivas
	std::vector<Variant> ag_val; // espejo de st["p"][id] de cada agenda (se lee al rearmar; después solo lo escribe avanzar)
	std::vector<double> ag_rv; // relación con el personaje de cada agenda, leída con la versión ag_rv_ver del mapa de relaciones
	std::vector<int64_t> ag_rv_ver;
	std::vector<double> t_x; // multiplicador de condiciones de cada tipo en la semana
	std::vector<int64_t> t_gen; // semana (contador de llamadas) en que se calculó t_x
	int64_t gen = 0;

	// ---- cupo compartido (RitmoEventos)
	bool rt_listo = false;
	double fichas_tope = 0.0, fichas_semana = 0.0, fichas_piso = 0.0, prob_semana = 0.0;
	int64_t silencio_max = 0, silencio_libre = 0;
	double prob_max = 0.0, ajuste_silencio = 0.0;
	std::vector<Variant> fuentes; // cupo_compartido › orden
	std::vector<double> cuota; // cuota de cada fuente (0 si no tiene)

	Variant k_menor, k_f, k_u, k_semana;
	StringName m_mapa, m_base, m_valores, p_version;

	static int64_t pantallas(const Array &evs, const Variant &k_menor);

protected:
	static void _bind_methods();

public:
	NucleoEventos();
	int64_t version() const;
	static int64_t mezcla(int64_t x); // = Huella.mezcla32 (para test_nativo)

	bool configurar_agendas(const Dictionary &t, const Dictionary &cfg);
	void avanzar(const Dictionary &pm, const Dictionary &oc, const Dictionary &ind, int64_t semilla, bool rearmar, Object *rel, Object *economia);

	int64_t elegir_agenda(const Dictionary &pm, const Dictionary &oc, const Dictionary &veces, int64_t semilla, int64_t ahora, bool empuje, int64_t umbral, int64_t sep) const;

	bool configurar_ritmo(const Dictionary &cupo, const Dictionary &director);
	double cupo(const Dictionary &s, const Array &ocurridos, const Array &urgentes, int64_t ahora);
	Array orden(const Dictionary &n) const;

	PackedInt32Array en_rango(const PackedInt32Array &dias, int64_t ini, int64_t fin) const;
	bool vence(const Array &pendientes, int64_t ahora) const;
};

} // namespace godot
