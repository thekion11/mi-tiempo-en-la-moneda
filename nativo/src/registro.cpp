// Registro de la extensión nativa de la simulación (GDExtension). Ver docs/NATIVO.md.
#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

#include "nucleo_prensa.h"
#include "nucleo_tendencia.h"
#include "nucleo_mazo.h"
#include "nucleo_regiones.h"
#include "nucleo_eventos.h"
#include "nucleo_personajes.h"
#include "nucleo_voz.h"
#include "nucleo_economia.h"
#include "nucleo_exterior.h"

using namespace godot;

static void iniciar_modulo(ModuleInitializationLevel p_nivel) {
	if (p_nivel != MODULE_INITIALIZATION_LEVEL_SCENE) {
		return;
	}
	GDREGISTER_CLASS(NucleoPrensa);
	GDREGISTER_CLASS(NucleoTendencia);
	GDREGISTER_CLASS(NucleoMazo);
	GDREGISTER_CLASS(NucleoRegiones);
	GDREGISTER_CLASS(NucleoEventos);
	GDREGISTER_CLASS(NucleoPersonajes);
	GDREGISTER_CLASS(NucleoVoz);
	GDREGISTER_CLASS(NucleoEconomia);
	GDREGISTER_CLASS(NucleoExterior);
}

static void terminar_modulo(ModuleInitializationLevel p_nivel) {
}

extern "C" {
GDExtensionBool GDE_EXPORT nucleo_iniciar(GDExtensionInterfaceGetProcAddress p_get_proc_address, GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	godot::GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
	init_obj.register_initializer(iniciar_modulo);
	init_obj.register_terminator(terminar_modulo);
	init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init_obj.init();
}
}
