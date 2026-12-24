// Personajes con profundidad en C++ (ruta nativa de la lectura del registro, el pase de deriva y el ánimo de ProfundidadPersonajes:
// sim/hechos_personajes.gd › leer, sim/deriva_personajes.gd › pase, sim/profundidad_personajes.gd › aplicar, recordar_en y animo_de).
// Mismo resultado bit a bit. Patrón de docs/NATIVO.md: la sección leyes.json › personajes_profundidad se compila una vez (configurar) a
// tablas por rasgo y tipo de hecho; la lectura junta los hechos en structs (sin diccionarios intermedios) y solo escribe el estado vivo
// (estado.extra["personajes"] y meta › acum). Lo que toca otros módulos (salida de un ministro, sorteo del arco de escándalo, titular de
// un área la primera vez, crear la ficha viva de quien aún no la tiene, ¿es de hacienda?) se pide a GDScript con una llamada: es raro.
#pragma once

#include <vector>

#include <godot_cpp/classes/object.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/array.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_float64_array.hpp>
#include <godot_cpp/variant/string.hpp>
#include <godot_cpp/variant/variant.hpp>

namespace godot {

class NucleoPersonajes : public RefCounted {
	GDCLASS(NucleoPersonajes, RefCounted)

	struct Vec { // = ProfundidadPersonajes._vector: [lealtad, relación, ambición, competencia, humor, éxito] con el rasgo; vacío si no hay hecho
		bool valido = false;
		double v[6] = { 0, 0, 0, 0, 0, 0 };
	};
	struct Hecho { // = el arreglo [veces, referencia, ¿es carta?] de HechosPersonajes._sumar
		int tipo = -1;
		int64_t n = 0;
		double veces = 0.0; // la cantidad con que se aplica (= float(x[1]) en aplicar)
		Variant ref;
		bool es_carta = false;
	};
	struct Acum { // personaje -> sus hechos, en el orden en que aparecieron (= acc de HechosPersonajes.leer)
		String id;
		int pid = -1; // su código en pids
		std::vector<Hecho> hechos;
	};
	struct Carta { // = cartas de HechosPersonajes.leer: carta jugada sin delegar -> [veces, ministro que la firmó]
		Variant cid;
		int64_t n = 0;
		Variant ministro;
	};
	struct Punto { // una fila de FichasPersonajes.agendas(): personaje (código en pids) y tipo de hecho (a favor o en contra)
		int pid = -1;
		int tipo = -1;
	};
	struct Miembro { // reacción de grupo del elenco ampliado (= HechosPersonajes._por_grupo)
		Variant id;
		double dl = 0.0;
	};

	bool listo = false;
	Dictionary cod_tipo; // tipo de hecho -> código (índice en nom_tipo)
	std::vector<Variant> nom_tipo;
	Dictionary cod_rasgo; // rasgo -> índice en vec (el último índice es «rasgo desconocido»: multiplicadores 1)
	std::vector<std::vector<Vec>> vec; // [rasgo][tipo]
	std::vector<double> humor_rasgo; // rasgos › humor (deriva: crisis y caja)
	std::vector<bool> acumulado; // [tipo] leyes.json › personajes_profundidad › acumulados
	Dictionary menores; // memoria › menores (conjunto)
	std::vector<std::vector<Miembro>> grupo; // [tipo] reacciones del elenco ampliado
	Dictionary cod_pid; // personaje -> código (índice en pids y pos_acc): así juntar sus hechos no compara textos
	std::vector<String> pids;
	std::vector<int> pos_acc; // código -> su lugar en la lista de la lectura en curso (-1 si aún no está)
	Dictionary cod_agenda; // FichasPersonajes.agendas() compilado: carta o categoría -> índice en puntos
	std::vector<std::vector<Punto>> puntos;
	bool hay_agendas = false;
	Dictionary mociones; // personajes_profundidad › mociones (moción -> ministerio)
	Dictionary titulos_mocion; // leyes.json › veto › mociones (id -> título)
	Dictionary cod_accion; // tipo de acción del registro -> código
	double an_mh = 0, an_mr = 0, an_ch = 0, an_cr = 0, hmax = 0;
	int64_t mem_max = 0, mem_olvido = 0;
	Dictionary hacienda; // id -> ¿su ficha base es de hacienda? (= ProfundidadPersonajes._hacienda: se pregunta una vez por id)
	struct Arcos { // leyes.json › personajes_profundidad › arcos (umbrales de ArcosPersonajes._buscar)
		double ren_leal = 0, ren_rel = 0, tra_leal = 0, tra_amb = 0, tra_prob = 0, rec_rel = 0, rec_leal = 0, asc_comp = 0, asc_leal = 0;
		double asc_amb = 0, asc_rebaja = 0, asc_prob = 0, esc_base = 0, esc_riesgo = 0;
		int64_t asc_exitos = 0;
		Dictionary tra_mult, esc_mult;
		Array tra_excluidos;
	} arc;
	bool arcos_listos = false;
	Array gab_tit; // gabinete con que se armó tit (MotorGabinete.titular solo depende del gabinete y de los datos)
	Dictionary tit; // categoría -> titular

	int t_carta, t_delegacion, t_delegacion_fallida, t_escandalo, t_ley_aprobada, t_ley_rechazada, t_veto, t_promulgo, t_presupuesto;
	int t_agenda_a_favor, t_agenda_en_contra, t_consejo_aceptado, t_consejo_ignorado;
	Variant k_tipo, k_etapa, k_detalle, k_gobierno, k_delegada, k_id, k_ministro, k_cartera, k_slot, k_carta, k_aprobada, k_resultado;
	Variant k_mocion, k_opcion, k_sale, k_categoria, k_titulo, k_cursor, k_acum, k_lealtad, k_relacion, k_ambicion, k_competencia;
	Variant k_humor, k_exitos, k_rasgo, k_arco, k_animo, k_memoria, k_semana, k_ref, k_fuera, k_ministerio, k_esc, k_herida, k_riesgo;
	Variant s_ascenso, s_reconciliacion, s_ambicioso;
	Variant s_vacio, s_traicion, s_escandalo, s_renuncia, s_molesto, s_preocupado, s_contento, s_neutral, s_presupuesto_extra;
	Variant s_vetada, s_insistida, s_promulgada, s_aprobar, s_presupuesto, s_posponer;
	StringName m_estado_de, m_salida, m_marcar_escandalo, m_titular, m_es_hacienda;

	int tipo_de(const Variant &t);
	int rasgo_de(const Variant &r) const;
	bool aplicar(Dictionary &st, const std::vector<Hecho> &lista, const std::vector<String> &refs, bool recordar, int64_t sem) const;
	void recordar_en(Dictionary &st, int tipo, const String &ref, int64_t sem) const;
	Variant animo_de(const Dictionary &st, const Variant &id, bool crisis, bool sin_caja, Object *prof);
	Variant animo_con(double hum, double rel, const Dictionary &st, const Variant &id, bool crisis, bool sin_caja, Object *prof);
	bool es_hacienda(const Variant &id, Object *prof);
	static double azar(int64_t semilla, int64_t sem, int64_t tipo, const String &id);
	Dictionary estado(Dictionary &todos, const Variant &id, Object *prof) const;
	int pid_de(const Variant &id);
	void sumar(std::vector<Acum> &acc, const Variant &id, int tipo, const Variant &ref, bool es_carta, int64_t n);
	void sumar_pid(std::vector<Acum> &acc, int pid, int tipo, const Variant &ref, bool es_carta, int64_t n);
	void gabinete_al_dia(const Array &gabinete);
	String titular(const Dictionary &cartas, const Variant &cid, Object *gab);
	static String de_ministerio(const String &slot, const Array &gabinete, const Dictionary &ministros, const Variant &k_ministerio);
	void agenda(const Dictionary &cartas, const String &cid, std::vector<Acum> &acc, int64_t n);
	void repartir(std::vector<Carta> &cartas_j, std::vector<Acum> &acc, const Dictionary &cartas, Object *gab);
	String titulo(const Dictionary &cartas, const Variant &cid) const;

protected:
	static void _bind_methods();

public:
	NucleoPersonajes();
	int64_t version() const;
	void reiniciar();
	bool configurar(const Dictionary &cfg, const Dictionary &agendas, const Array &ampliado, const Dictionary &titulos_mocion);
	void pase(const Dictionary &todos, const Array &elenco, const PackedFloat64Array &k, const PackedFloat64Array &par, bool crisis, bool sin_caja,
			const Dictionary &acum, int64_t sem, const Dictionary &cartas, Object *prof);
	void leer(const Dictionary &mt, const Array &reg, const Dictionary &todos, const Dictionary &tocados, int64_t sem, const Array &gabinete,
			const Dictionary &ministros, const Dictionary &cartas, Object *prof, Object *gab, Object *arcos);
	void animos(const Dictionary &todos, const Variant &ids, bool crisis, bool sin_caja, Object *prof);
	Array buscar(const Dictionary &todos, const Array &elenco, const Array &gabinete, const Dictionary &vividos, const Dictionary &grupos,
			const Dictionary &ministros, int64_t semilla, int64_t sem);
	double sorteo(int64_t semilla, int64_t sem, int64_t tipo, const String &id) const;
};

} // namespace godot
