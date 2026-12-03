import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/api_client.dart';
import '../../core/auth_service.dart';
import '../../core/modelos.dart';
import '../../core/subscription_service.dart';
import '../../core/tema.dart';
import '../../core/usage_service.dart';
import '../../core/update_service.dart';
import '../../core/data_sync_service.dart';
import '../../core/parental_service.dart';
import '../assistant/assistant_view.dart';
import '../auth/auth_page.dart';
import '../distractions/distraction_settings_page.dart';
import '../focus/focus_page.dart';
import '../launcher/launcher_screen.dart';
import '../parental/parental_control_page.dart';
import '../roadmap/roadmap_view.dart';
import '../progress/progress_view.dart';
import '../tutorial/tutorial_guide_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  List<Tarea> tareas = [];
  bool cargando = true;
  bool creando = false;
  String? error;
  int pestana = 0;
  bool enModoLauncher = false;
  bool _tutorialCompletado = true;
  bool _mostrarCompletadas = false;
  bool _mostrarAvisoMonetizacion = true;
  final Set<int> _completadasExpandidas = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    cargar();

    AuthService.esTutorialCompletado().then((listo) {
      if (!listo && mounted) {
        setState(() => _tutorialCompletado = false);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _lanzarTutorialInicial();
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateService.comprobarActualizacion(context);
      DataSyncService.comprobarDatosAlIniciar(context);
    });

    UsageService.onHomePressed = () {
      if (mounted) setState(() => enModoLauncher = true);
    };

    UsageService.fueIniciadoDesdeHome().then((desdeHome) {
      if (desdeHome && mounted) {
        setState(() => enModoLauncher = true);
      }
    });
  }

  void _lanzarTutorialInicial() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TutorialGuidePage(
          bloqueante: true,
          onCompletado: () {
            if (mounted) setState(() => _tutorialCompletado = true);
          },
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    UsageService.onHomePressed = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      cargar();
    }
  }

  void aviso(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  Future<void> salir() async {
    await AuthService.cerrarSesion();
    if (!mounted) return;
    Navigator.of(context)
        .pushReplacement(MaterialPageRoute(builder: (_) => const AuthPage()));
  }

  Future<void> cargar() async {
    try {
      ParentalService.sincronizarRestricciones();
      ParentalService.sincronizarMisAppsInstaladas();
      final r = await dio.get('/tasks');
      final lista = <Tarea>[];
      for (final t in r.data['tasks'] as List) {
        lista.add(Tarea(
          t['id'],
          t['title'],
          [
            for (final s in t['steps'] as List)
              Paso(s['id'], s['title'], s['minutes'], s['done'] == true)
          ],
          fechaProgramada: t['scheduled_date']?.toString(),
        ));
      }
      if (!mounted) return;
      setState(() {
        tareas = lista;
        cargando = false;
        error = null;
      });
    } on DioException catch (e) {
      if (!mounted) return;
      if (e.response?.statusCode == 401) {
        await salir();
        return;
      }
      setState(() {
        cargando = false;
        error = mensajeError(e);
      });
    }
  }

  Future<void> nuevaTarea() async {
    final datos = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => const _DialogoNuevaMisionManual(),
    );
    if (datos == null) return;

    setState(() => creando = true);
    try {
      await dio.post('/tasks/manual', data: datos);
      await cargar();
      if (mounted) aviso('¡Misión agregada exitosamente!');
    } on DioException catch (e) {
      if (mounted) {
        if (e.response?.statusCode == 403 ||
            (e.response?.data is Map && e.response?.data['requires_plus'] == true)) {
          final msg = e.response?.data is Map ? e.response?.data['error']?.toString() : null;
          SubscriptionService.mostrarModalPlus(context, motivo: msg).then((_) => cargar());
        } else {
          aviso(mensajeError(e));
        }
      }
    } finally {
      if (mounted) setState(() => creando = false);
    }
  }

  Future<void> marcar(Tarea tarea, Paso paso, bool valor) async {
    setState(() => paso.hecho = valor);
    try {
      await dio.patch('/tasks/${tarea.id}/steps/${paso.id}',
          data: {'done': valor});
      if (tarea.pasos.every((p) => p.hecho)) {
        await cargar();
      }
    } on DioException catch (e) {
      if (!mounted) return;
      setState(() => paso.hecho = !valor);
      aviso(mensajeError(e));
    }
  }

  Future<void> iniciarSesion(Tarea tarea, Paso paso) async {
    try {
      final r = await dio.post('/sessions', data: {'step_id': paso.id});
      if (!mounted) return;
      final terminada = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => FocusPage(
            sesionId: r.data['id'],
            titulo: paso.titulo,
            minutos: r.data['est_minutes'],
          ),
        ),
      );
      if (terminada == true) await cargar();
    } on DioException catch (e) {
      if (mounted) aviso(mensajeError(e));
    }
  }

  Future<void> eliminar(Tarea tarea) async {
    final seguro = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('¿ELIMINAR MISIÓN?', style: hud(11, color: Colores.coral)),
        content: Text(tarea.titulo),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancelar')),
          FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Colores.coral,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Eliminar')),
        ],
      ),
    );
    if (seguro != true) return;
    try {
      await dio.delete('/tasks/${tarea.id}');
      if (!mounted) return;
      setState(() => tareas.remove(tarea));
    } on DioException catch (e) {
      if (mounted) aviso(mensajeError(e));
    }
  }

  Future<void> editarTarea(Tarea tarea) async {
    final datos = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => _DialogoNuevaMisionManual(tareaAEditar: tarea),
    );
    if (datos == null) return;

    setState(() => cargando = true);
    try {
      await dio.put('/tasks/${tarea.id}', data: datos);
      await cargar();
      if (mounted) aviso('¡Misión actualizada exitosamente!');
    } on DioException catch (e) {
      if (mounted) aviso(mensajeError(e));
    } finally {
      if (mounted) setState(() => cargando = false);
    }
  }

  Widget fila(Tarea t, Paso p) {
    final gestor = GestorTema.instancia;
    final esActual = !p.hecho && identical(p, t.siguiente);

    final bgFila = esActual
        ? (gestor.esMaduro
            ? const Color(0xFF38BDF8).withValues(alpha: 0.12)
            : (gestor.esCalido
                ? const Color(0xFFF59E0B).withValues(alpha: 0.14)
                : (gestor.esMonocromo
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colores.violeta.withValues(alpha: 0.16))))
        : (p.hecho ? Colors.transparent : gestor.colorFondo.withValues(alpha: 0.5));

    final bordeFila = esActual
        ? gestor.colorAcento
        : (p.hecho ? Colors.transparent : gestor.colorBorde);

    final radioFila = gestor.esMaduro
        ? 12.0
        : (gestor.esCalido ? 10.0 : (gestor.esMonocromo ? 4.0 : 5.0));

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bgFila,
        borderRadius: BorderRadius.circular(radioFila),
        border: Border.all(
          color: bordeFila,
          width: esActual ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: [
          // Casilla de verificación adaptada a cada tema visual
          CasillaTema(
            valor: p.hecho,
            onChanged: (val) => marcar(t, p, val),
            tamano: 28,
            colorActivo: gestor.esMaduro
                ? const Color(0xFF38BDF8)
                : (gestor.esCalido
                    ? const Color(0xFFF59E0B)
                    : (gestor.esMonocromo ? Colors.white : Colores.menta)),
          ),
          const SizedBox(width: 12),
          // Título y Chips con tipografía adaptativa
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.titulo,
                  style: fuenteCuerpo(
                    fontSize: 15,
                    fontWeight: esActual ? FontWeight.w700 : FontWeight.w500,
                    height: 1.2,
                    color: p.hecho
                        ? Colores.tenue
                        : (esActual ? (gestor.esMonocromo ? Colors.white : gestor.colorAcento) : Colors.white),
                    decoration: p.hecho ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    // Chip minutos
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: gestor.colorFondo,
                        borderRadius: BorderRadius.circular(gestor.esMaduro ? 6 : (gestor.esCalido ? 6 : 3)),
                        border: Border.all(color: gestor.colorBorde, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.schedule_rounded, size: 12, color: gestor.esCalido ? const Color(0xFFA8A29E) : Colores.tenue),
                          const SizedBox(width: 4),
                          Text(
                            '${p.minutos} min',
                            style: fuenteSubtitulo(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: gestor.esCalido ? const Color(0xFFA8A29E) : Colores.tenue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Chip XP
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: (gestor.esCalido ? const Color(0xFFF59E0B) : (gestor.esMonocromo ? Colors.white : Colores.sol)).withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(gestor.esMaduro ? 6 : (gestor.esCalido ? 6 : 3)),
                        border: Border.all(
                          color: (gestor.esCalido ? const Color(0xFFF59E0B) : (gestor.esMonocromo ? Colors.white : Colores.sol)).withValues(alpha: 0.7),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.bolt_rounded, size: 13, color: gestor.esCalido ? const Color(0xFFF59E0B) : (gestor.esMonocromo ? Colors.white : Colores.sol)),
                          const SizedBox(width: 2),
                          Text(
                            '+${p.minutos} XP',
                            style: fuenteSubtitulo(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: gestor.esCalido ? const Color(0xFFF59E0B) : (gestor.esMonocromo ? Colors.white : Colores.sol),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (esActual) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: gestor.colorAcento,
                          borderRadius: BorderRadius.circular(gestor.esMaduro ? 6 : (gestor.esCalido ? 6 : 2)),
                        ),
                        child: Text(
                          'ACTUAL',
                          style: hud(
                            7,
                            color: gestor.esMonocromo ? Colors.black : (gestor.esMaduro ? const Color(0xFF0F172A) : Colores.noche),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // Botón Iniciar Sesión con animación de pulso y diseño adaptativo
          if (!p.hecho)
            _PulsoBoton(
              activo: esActual,
              child: GestureDetector(
                onTap: () => iniciarSesion(t, p),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: esActual
                        ? (gestor.esMonocromo ? Colors.white : (gestor.esMaduro ? gestor.colorAcento : (gestor.esCalido ? const Color(0xFFF59E0B) : Colores.sol)))
                        : (gestor.esMonocromo ? const Color(0xFF262626) : (gestor.esMaduro ? const Color(0xFF334155) : (gestor.esCalido ? const Color(0xFF443831) : Colores.violeta))),
                    borderRadius: BorderRadius.circular(gestor.esMaduro ? 12 : (gestor.esCalido ? 10 : (gestor.esMonocromo ? 4 : 5))),
                    border: Border.all(
                      color: gestor.esMonocromo
                          ? (esActual ? Colors.white : const Color(0xFF404040))
                          : Colors.black.withValues(alpha: 0.3),
                      width: 1.5,
                    ),
                    boxShadow: gestor.esArcade
                        ? [
                            BoxShadow(
                              color: esActual ? Colores.solSombra : Colores.violetaSombra,
                              offset: const Offset(0, 3),
                              blurRadius: 0,
                            ),
                          ]
                        : (gestor.esMaduro
                            ? [
                                BoxShadow(
                                  color: esActual ? const Color(0xFF38BDF8).withValues(alpha: 0.4) : Colors.black26,
                                  offset: const Offset(0, 3),
                                  blurRadius: 8,
                                ),
                              ]
                            : null),
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: esActual
                        ? (gestor.esMonocromo ? Colors.black : (gestor.esMaduro ? const Color(0xFF0F172A) : Colores.noche))
                        : Colors.white,
                    size: 26,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget tarjeta(Tarea t, {bool minimizada = false}) {
    final gestor = GestorTema.instancia;
    final progreso = t.pasos.isEmpty ? 0.0 : t.hechos / t.pasos.length;
    final porcentaje = (progreso * 100).round();
    final expandida = !minimizada || _completadasExpandidas.contains(t.id);

    final colorEstado = t.completa
        ? (gestor.esMonocromo ? Colors.white : Colores.menta)
        : (gestor.esMonocromo ? Colors.white : gestor.colorAcento);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TarjetaJuego(
        borde: t.completa
            ? (gestor.esMonocromo ? Colors.white : Colores.menta)
            : (t.siguiente != null ? gestor.colorAcento : gestor.colorBorde),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cabecera de la misión
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: colorEstado.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(gestor.esMaduro ? 6 : (gestor.esCalido ? 6 : 3)),
                    border: Border.all(
                      color: colorEstado,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    t.completa ? 'LOGRADA' : 'MISIÓN',
                    style: hud(8, color: colorEstado),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    t.titulo,
                    style: fuenteTitulo(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      color: t.completa
                          ? Colores.tenue
                          : (gestor.esMonocromo ? Colors.white : (gestor.esMaduro ? const Color(0xFFF8FAFC) : Colores.luna)),
                      decoration: t.completa ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                if (minimizada) ...[
                  IconButton(
                    icon: Icon(
                      expandida ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      color: colorEstado,
                      size: 22,
                    ),
                    tooltip: expandida ? 'Plegar pasos' : 'Ver pasos',
                    onPressed: () {
                      setState(() {
                        if (_completadasExpandidas.contains(t.id)) {
                          _completadasExpandidas.remove(t.id);
                        } else {
                          _completadasExpandidas.add(t.id);
                        }
                      });
                    },
                  ),
                ],
                IconButton(
                  icon: Icon(Icons.edit_outlined,
                      color: gestor.colorAcento, size: 20),
                  tooltip: 'Editar misión',
                  onPressed: () => editarTarea(t),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded,
                      color: Colores.tenue, size: 22),
                  tooltip: 'Eliminar misión',
                  onPressed: () => eliminar(t),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Barra de progreso y contador
            Row(
              children: [
                Expanded(
                  child: BarraJuego(
                    valor: progreso,
                    color: colorEstado,
                    alto: 6,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '$porcentaje%',
                  style: hud(8, color: t.completa ? colorEstado : (gestor.esMonocromo ? Colors.white : Colores.sol)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    t.completa
                        ? '¡Misión cumplida! ${t.hechos} de ${t.pasos.length} pasos (${t.minutosTotales} min foco)'
                        : '${t.hechos} de ${t.pasos.length} pasos completados (${t.minutosTotales} min foco)',
                    style: fuenteSubtitulo(
                      color: t.completa ? colorEstado : (gestor.esCalido ? const Color(0xFFA8A29E) : Colores.tenue),
                      fontSize: 12,
                      fontWeight: t.completa ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                ),
                if (t.fechaProgramada != null && t.fechaProgramada!.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colores.violeta.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: Colores.violeta.withValues(alpha: 0.6), width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_month_rounded, size: 12, color: Colores.sol),
                        const SizedBox(width: 4),
                        Text(
                          t.fechaProgramada!,
                          style: const TextStyle(
                            color: Colores.luna,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
            if (expandida) ...[
              const SizedBox(height: 8),
              const Divider(color: Colores.borde, height: 1),
              const SizedBox(height: 6),
              for (final p in t.pasos) fila(t, p),
            ],
          ],
        ),
      ),
    );
  }

  Widget cuerpo() {
    if (cargando) {
      return const Center(child: CircularProgressIndicator(color: Colores.sol));
    }
    if (error != null && tareas.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colores.coral)),
              const SizedBox(height: 12),
              BotonJuego(
                  texto: 'Reintentar', expandir: false, onPressed: cargar),
            ],
          ),
        ),
      );
    }
    if (pestana == 4) {
      return const DistractionSettingsPage(embedded: true);
    }
    if (pestana == 3) {
      return ProgressView(
        xp: xpTotal(tareas),
        misionesCompletas: tareas.where((t) => t.completa).length,
      );
    }
    if (pestana == 2) {
      return RoadmapView(tareas: tareas, onIniciar: iniciarSesion);
    }
    if (pestana == 1) {
      return AssistantView(
        onMisionCreada: cargar,
        onIrAMisiones: () => setState(() => pestana = 0),
      );
    }

    final activas = tareas.where((t) => !t.completa).toList();
    final completadas = tareas.where((t) => t.completa).toList();

    return RefreshIndicator(
      onRefresh: cargar,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
        children: [
          if (_mostrarAvisoMonetizacion) ...[
            _AvisoMonetizacionBanner(
              onCerrar: () => setState(() => _mostrarAvisoMonetizacion = false),
              onVerPlus: () => SubscriptionService.mostrarModalPlus(context).then((_) => cargar()),
            ),
            const SizedBox(height: 12),
          ],
          if (tareas.isEmpty)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Text(
                'Aún no tienes misiones.\nToca «Nueva misión» para crear una manualmente\no usa la pestaña «Ayudante» para dividirlas con IA.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, color: Colores.tenue),
              ),
            )
          else ...[
            if (activas.isEmpty && completadas.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colores.menta.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colores.menta, width: 1.5),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.emoji_events_rounded, color: Colores.sol, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('¡MISIÓN CUMPLIDA!', style: hud(10, color: Colores.menta)),
                          const SizedBox(height: 4),
                          const Text(
                            'Has completado todas tus misiones pendientes. Crea una nueva misión arriba o revisa las completadas abajo.',
                            style: TextStyle(color: Colores.luna, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            for (final t in activas) tarjeta(t),
            if (completadas.isNotEmpty) ...[
              const SizedBox(height: 8),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _mostrarCompletadas = !_mostrarCompletadas),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colores.nocheClara,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colores.menta.withValues(alpha: 0.5),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.check_circle_rounded, color: Colores.menta, size: 20),
                      const SizedBox(width: 10),
                      Text(
                        'COMPLETADAS (${completadas.length})',
                        style: hud(9, color: Colores.menta),
                      ),
                      const Spacer(),
                      Text(
                        _mostrarCompletadas ? 'Ocultar' : 'Ver completadas',
                        style: const TextStyle(color: Colores.tenue, fontSize: 12),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        _mostrarCompletadas ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                        color: Colores.menta,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              if (_mostrarCompletadas) ...[
                const SizedBox(height: 12),
                for (final t in completadas) tarjeta(t, minimizada: true),
              ],
            ],
          ],
          const SizedBox(height: 24),
          Center(
            child: Text(
              'v${UpdateService.nombreVersionActual} • InfocusMind',
              style: TextStyle(
                color: Colores.tenue.withValues(alpha: 0.28),
                fontSize: 11,
                letterSpacing: 0.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (enModoLauncher) {
      return LauncherScreen(
        onAbrirAppCompleta: () {
          setState(() => enModoLauncher = false);
          cargar();
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        centerTitle: false,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(!GestorTema.instancia.esArcade ? 8 : 6),
                border: Border.all(color: GestorTema.instancia.colorAcento, width: 1.5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(!GestorTema.instancia.esArcade ? 6 : 4),
                child: Image.asset(
                  'assets/images/logo.jpg',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      Icon(Icons.psychology, size: 20, color: GestorTema.instancia.colorAcento),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text('InfocusMind', style: hud(12, color: Colores.luna)),
          ],
        ),
        actions: [
          InkWell(
            onTap: () => SubscriptionService.mostrarModalPlus(context).then((_) => cargar()),
            borderRadius: BorderRadius.circular(8),
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Colores.sol, Color(0xFFFF9100)],
                ),
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colores.sol.withValues(alpha: 0.4),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.workspace_premium_rounded, color: Colores.noche, size: 16),
                  SizedBox(width: 4),
                  Text(
                    'PLUS',
                    style: TextStyle(
                      color: Colores.noche,
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                      letterSpacing: 0.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.palette_outlined, color: GestorTema.instancia.colorAcento),
            tooltip: 'Estilo Visual (Juvenil / Maduro / Cálido / Blanco y Negro)',
            onPressed: () => mostrarSelectorTema(context),
          ),
          IconButton(
            icon: const Icon(Icons.help_outline_rounded, color: Colores.menta),
            tooltip: 'Cómo funciona InfocusMind (Tutorial)',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const TutorialGuidePage()),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded, color: Colores.luna),
            tooltip: 'Más opciones',
            color: Colores.nocheClara,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Colores.borde),
            ),
            onSelected: (val) {
              if (val == 'launcher') {
                setState(() => enModoLauncher = true);
              } else if (val == 'parental') {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ParentalControlPage()),
                );
              } else if (val == 'sync_data') {
                DataSyncService.comprobarManualmente(context);
              } else if (val == 'check_update') {
                UpdateService.comprobarActualizacion(context);
              } else if (val == 'logout') {
                salir();
              }
            },
            itemBuilder: (ctx) => [
              const PopupMenuItem(
                value: 'launcher',
                child: Row(
                  children: [
                    Icon(Icons.home_rounded, color: Colores.cian, size: 20),
                    SizedBox(width: 10),
                    Text('Modo Launcher', style: TextStyle(color: Colors.white, fontSize: 13)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'parental',
                child: Row(
                  children: [
                    Icon(Icons.family_restroom_rounded, color: Colores.lila, size: 20),
                    SizedBox(width: 10),
                    Text('Control Parental', style: TextStyle(color: Colors.white, fontSize: 13)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'sync_data',
                child: Row(
                  children: [
                    Icon(Icons.cloud_download_rounded, color: Colores.sol, size: 20),
                    SizedBox(width: 10),
                    Text('Descargar datos (OTA)', style: TextStyle(color: Colores.sol, fontSize: 13)),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'check_update',
                child: Row(
                  children: [
                    Icon(Icons.system_update_rounded, color: Colores.menta, size: 20),
                    SizedBox(width: 10),
                    Text('Buscar actualización', style: TextStyle(color: Colores.menta, fontSize: 13)),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded, color: Colores.coral, size: 20),
                    SizedBox(width: 10),
                    Text('Cerrar sesión', style: TextStyle(color: Colores.coral, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: HudNivel(xp: xpTotal(tareas)),
          ),
          if (creando)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: TarjetaJuego(
                borde: Colores.sol,
                child: Row(
                  children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 3, color: Colores.sol),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'GUARDANDO TU MISIÓN...',
                        style: hud(8, color: Colores.sol),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(child: cuerpo()),
        ],
      ),
      floatingActionButton: pestana == 0
          ? BotonJuego(
              texto: 'Nueva misión',
              icono: Icons.add_rounded,
              color: Colores.violeta,
              sombra: Colores.violetaSombra,
              expandir: false,
              onPressed: creando ? null : nuevaTarea,
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: pestana,
        onDestinationSelected: (i) {
          if (!_tutorialCompletado && i != 0) {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                backgroundColor: Colores.nocheClara,
                content: const Text(
                  '🔒 Completa el tutorial para desbloquear esta función',
                  style: TextStyle(color: Colores.luna, fontSize: 13),
                ),
                action: SnackBarAction(
                  label: 'Ver tutorial',
                  textColor: Colores.sol,
                  onPressed: _lanzarTutorialInicial,
                ),
              ),
            );
            return;
          }
          setState(() => pestana = i);
        },
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.checklist_rounded), label: 'Misiones'),
          NavigationDestination(
              icon: Icon(Icons.smart_toy_outlined),
              selectedIcon: Icon(Icons.smart_toy_rounded),
              label: 'Ayudante'),
          NavigationDestination(icon: Icon(Icons.map_rounded), label: 'Mapa'),
          NavigationDestination(
              icon: Icon(Icons.emoji_events_rounded), label: 'Logros'),
          NavigationDestination(
              icon: Icon(Icons.shield_outlined),
              selectedIcon: Icon(Icons.shield_rounded),
              label: 'Bloqueo'),
        ],
      ),
    );
  }
}

class _DialogoNuevaMisionManual extends StatefulWidget {
  final Tarea? tareaAEditar;
  const _DialogoNuevaMisionManual({this.tareaAEditar});

  @override
  State<_DialogoNuevaMisionManual> createState() => _DialogoNuevaMisionManualState();
}

class _DialogoNuevaMisionManualState extends State<_DialogoNuevaMisionManual> {
  final tituloCtrl = TextEditingController();
  final detallesCtrl = TextEditingController();
  final minutosPersonalizadosCtrl = TextEditingController();
  int minutosSeleccionados = 25;
  bool duracionPersonalizada = false;
  DateTime fechaSeleccionada = DateTime.now();

  bool expandirPasos = false;
  final List<TextEditingController> pasosTitulos = [];
  final List<int> pasosMinutos = [];

  final duracionesRapidas = [15, 25, 30, 45, 60];

  @override
  void initState() {
    super.initState();
    if (widget.tareaAEditar != null) {
      final t = widget.tareaAEditar!;
      tituloCtrl.text = t.titulo;
      minutosSeleccionados = t.minutosTotales > 0 ? t.minutosTotales : 25;
      if (!duracionesRapidas.contains(minutosSeleccionados)) {
        duracionPersonalizada = true;
        minutosPersonalizadosCtrl.text = minutosSeleccionados.toString();
      }
      if (t.fechaProgramada != null && t.fechaProgramada!.isNotEmpty) {
        try {
          final partes = t.fechaProgramada!.split('-');
          if (partes.length == 3) {
            fechaSeleccionada = DateTime(
              int.parse(partes[0]),
              int.parse(partes[1]),
              int.parse(partes[2]),
            );
          }
        } catch (_) {}
      }
      if (t.pasos.isNotEmpty) {
        expandirPasos = true;
        for (final p in t.pasos) {
          pasosTitulos.add(TextEditingController(text: p.titulo));
          pasosMinutos.add(p.minutos);
        }
      }
    }
  }

  @override
  void dispose() {
    tituloCtrl.dispose();
    detallesCtrl.dispose();
    minutosPersonalizadosCtrl.dispose();
    for (final c in pasosTitulos) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> elegirFecha() async {
    final ahora = DateTime.now();
    final f = await showDatePicker(
      context: context,
      initialDate: fechaSeleccionada,
      firstDate: ahora.subtract(const Duration(days: 30)),
      lastDate: ahora.add(const Duration(days: 365)),
      helpText: 'CALENDARIO DE MISIÓN',
      cancelText: 'CANCELAR',
      confirmText: 'SELECCIONAR',
      builder: (context, child) {
        return Theme(
          data: ThemeData.dark().copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Colores.cian,
              onPrimary: Colores.noche,
              surface: Colores.nocheClara,
              onSurface: Colores.luna,
            ),
            dialogTheme: const DialogThemeData(backgroundColor: Colores.nocheClara),
          ),
          child: child!,
        );
      },
    );
    if (f != null) {
      setState(() => fechaSeleccionada = f);
    }
  }

  String textoFecha(DateTime d) {
    final ahora = DateTime.now();
    final hoy = DateTime(ahora.year, ahora.month, ahora.day);
    final comp = DateTime(d.year, d.month, d.day);
    if (comp == hoy) return 'Hoy (${d.day}/${d.month})';
    if (comp == hoy.add(const Duration(days: 1))) return 'Mañana (${d.day}/${d.month})';
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  void agregarPasoManual() {
    setState(() {
      pasosTitulos.add(TextEditingController());
      pasosMinutos.add(15);
    });
  }

  void quitarPaso(int index) {
    setState(() {
      pasosTitulos[index].dispose();
      pasosTitulos.removeAt(index);
      pasosMinutos.removeAt(index);
    });
  }

  void guardar() {
    final t = tituloCtrl.text.trim();
    if (t.isEmpty) return;

    var mins = minutosSeleccionados;
    if (duracionPersonalizada) {
      final p = int.tryParse(minutosPersonalizadosCtrl.text.trim());
      if (p != null && p > 0) mins = p.clamp(1, 480);
    }

    final fechaStr =
        '${fechaSeleccionada.year}-${fechaSeleccionada.month.toString().padLeft(2, '0')}-${fechaSeleccionada.day.toString().padLeft(2, '0')}';

    final pasos = <Map<String, dynamic>>[];
    for (var i = 0; i < pasosTitulos.length; i++) {
      final st = pasosTitulos[i].text.trim();
      if (st.isNotEmpty) {
        bool done = false;
        if (widget.tareaAEditar != null && i < widget.tareaAEditar!.pasos.length) {
          done = widget.tareaAEditar!.pasos[i].hecho;
        }
        pasos.add({'title': st, 'minutes': pasosMinutos[i], 'done': done});
      }
    }

    Navigator.pop(context, {
      'title': t,
      'details': detallesCtrl.text.trim(),
      'minutes': mins,
      'scheduled_date': fechaStr,
      'steps': pasos,
    });
  }

  @override
  Widget build(BuildContext context) {
    final gestor = GestorTema.instancia;
    final radioDialogo = gestor.esMaduro ? 16.0 : (gestor.esCalido ? 14.0 : (gestor.esMonocromo ? 8.0 : 8.0));
    final radioChip = gestor.esMaduro ? 8.0 : (gestor.esCalido ? 8.0 : (gestor.esMonocromo ? 4.0 : 5.0));

    return AlertDialog(
      backgroundColor: gestor.colorSuperficie,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radioDialogo),
        side: BorderSide(color: gestor.colorAcento, width: gestor.esArcade ? 2 : 1.2),
      ),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20),
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: gestor.colorAcento.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(radioChip),
            ),
            child: Icon(Icons.edit_calendar_rounded, color: gestor.colorAcento, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.tareaAEditar != null ? 'EDITAR MISIÓN' : 'NUEVA MISIÓN',
              style: hud(12, color: gestor.colorAcento),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),
              TextField(
                controller: tituloCtrl,
                maxLength: 200,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: '¿Qué tienes que hacer?',
                  hintText: 'Ej: Leer capítulo 3 de Historia',
                  counterText: '',
                  suffixIcon: IconButton(
                    icon: Icon(Icons.mic_rounded, color: gestor.colorAcento),
                    tooltip: 'Dictar por voz (Interfaz Invisible)',
                    onPressed: () async {
                      final texto = await UsageService.escucharVoz(
                        prompt: '¿Qué misión deseas realizar?',
                      );
                      if (texto != null && texto.trim().isNotEmpty) {
                        tituloCtrl.text = texto.trim();
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Selector de Fecha con Calendario
              Text('FECHA DE REALIZACIÓN', style: hud(8, color: Colors.white)),
              const SizedBox(height: 6),
              InkWell(
                onTap: elegirFecha,
                borderRadius: BorderRadius.circular(radioChip),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: gestor.colorFondo,
                    borderRadius: BorderRadius.circular(radioChip),
                    border: Border.all(color: gestor.colorBorde, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_month_rounded, color: gestor.colorAcento, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          textoFecha(fechaSeleccionada),
                          style: fuenteCuerpo(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      Text('CAMBIAR', style: hud(8, color: gestor.colorAcento)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Selector de Duración / Tiempo
              Text('DURACIÓN ESTIMADA', style: hud(8, color: Colors.white)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in duracionesRapidas)
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          minutosSeleccionados = d;
                          duracionPersonalizada = false;
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: (!duracionPersonalizada && minutosSeleccionados == d)
                              ? gestor.colorAcento.withValues(alpha: 0.25)
                              : gestor.colorFondo,
                          borderRadius: BorderRadius.circular(radioChip),
                          border: Border.all(
                            color: (!duracionPersonalizada && minutosSeleccionados == d)
                                ? gestor.colorAcento
                                : gestor.colorBorde,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          '$d min',
                          style: fuenteSubtitulo(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: (!duracionPersonalizada && minutosSeleccionados == d)
                                ? Colors.white
                                : Colores.tenue,
                          ),
                        ),
                      ),
                    ),
                  GestureDetector(
                    onTap: () {
                      setState(() => duracionPersonalizada = true);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: duracionPersonalizada ? gestor.colorAcento.withValues(alpha: 0.25) : gestor.colorFondo,
                        borderRadius: BorderRadius.circular(radioChip),
                        border: Border.all(
                          color: duracionPersonalizada ? gestor.colorAcento : gestor.colorBorde,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        'Otro',
                        style: fuenteSubtitulo(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: duracionPersonalizada ? Colors.white : Colores.tenue,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              if (duracionPersonalizada) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: minutosPersonalizadosCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Minutos personalizados (ej: 40)',
                    counterText: '',
                  ),
                ),
              ],
              const SizedBox(height: 14),

              // Pasos manuales opcionales
              Row(
                children: [
                  Expanded(
                    child: Text('PASOS MANUALES', style: hud(8, color: Colores.tenue)),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                    onPressed: () {
                      setState(() {
                        expandirPasos = true;
                      });
                      agregarPasoManual();
                    },
                    icon: Icon(Icons.add, size: 16, color: gestor.colorAcento),
                    label: Text('Añadir paso', style: TextStyle(color: gestor.colorAcento, fontSize: 12)),
                  ),
                ],
              ),

              if (expandirPasos && pasosTitulos.isNotEmpty) ...[
                for (var i = 0; i < pasosTitulos.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: pasosTitulos[i],
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: 'Paso ${i + 1}',
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: gestor.colorFondo,
                            borderRadius: BorderRadius.circular(radioChip),
                            border: Border.all(color: gestor.colorBorde),
                          ),
                          child: DropdownButton<int>(
                            value: pasosMinutos[i],
                            underline: const SizedBox(),
                            isDense: true,
                            dropdownColor: gestor.colorSuperficie,
                            items: [5, 10, 15, 20, 25, 30, 45]
                                .map((m) => DropdownMenuItem(
                                      value: m,
                                      child: Text('$m m', style: const TextStyle(fontSize: 12, color: Colors.white)),
                                    ))
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setState(() => pasosMinutos[i] = v);
                              }
                            },
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18, color: Colores.coral),
                          onPressed: () => quitarPaso(i),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar', style: TextStyle(color: Colores.tenue)),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: gestor.colorSecundario,
            foregroundColor: gestor.esMonocromo ? Colors.black : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radioChip)),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          ),
          onPressed: guardar,
          child: Text(
            widget.tareaAEditar != null ? 'Guardar Cambios' : 'Crear Misión',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _PulsoBoton extends StatefulWidget {
  final Widget child;
  final bool activo;
  const _PulsoBoton({required this.child, required this.activo});
  @override
  State<_PulsoBoton> createState() => _PulsoBotonState();
}

class _PulsoBotonState extends State<_PulsoBoton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 850),
  )..repeat(reverse: true);
  late final Animation<double> _s = Tween<double>(begin: 1.0, end: 1.08)
      .animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.activo) return widget.child;
    return ScaleTransition(scale: _s, child: widget.child);
  }
}

class _AvisoMonetizacionBanner extends StatelessWidget {
  final VoidCallback onCerrar;
  final VoidCallback onVerPlus;

  const _AvisoMonetizacionBanner({
    required this.onCerrar,
    required this.onVerPlus,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colores.nocheClara,
            Colores.noche,
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colores.sol, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colores.sol.withValues(alpha: 0.2),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colores.sol.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.workspace_premium_rounded, color: Colores.sol, size: 20),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'InfocusMind Plus & Optimización',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: Colores.menta.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'v1.1.9',
                            style: TextStyle(
                              color: Colores.menta,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Text(
                      'Modo Enfoque, Misiones IA & Pagos Oficiales',
                      style: TextStyle(color: Colores.sol, fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              IconButton(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                icon: const Icon(Icons.close_rounded, color: Colores.tenue, size: 18),
                onPressed: onCerrar,
                tooltip: 'Ocultar aviso',
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            '• Modo Launcher & Bloqueo de Apps: Oculta redes sociales y juegos mientras estudias.\n• Plan Free vs. Plus: 10 acciones de IA y 5 mapas gratuitos, o Plus ilimitado con pasarela de pago (Tarjeta, Google Pay, PayPal).\n• Recuperación con Bot de Seguridad en el login con verificación en tiempo real.',
            style: TextStyle(color: Colores.luna, fontSize: 11, height: 1.4),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colores.sol,
                  foregroundColor: Colores.noche,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: onVerPlus,
                icon: const Icon(Icons.bolt_rounded, size: 16),
                label: const Text(
                  'Ver Planes & Botones de Pago',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Colores.tenue,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                onPressed: onCerrar,
                child: const Text('Entendido', style: TextStyle(fontSize: 11)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
