import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../core/parental_service.dart';
import '../../core/tema.dart';

class ParentalControlPage extends StatefulWidget {
  const ParentalControlPage({super.key});

  @override
  State<ParentalControlPage> createState() => _ParentalControlPageState();
}

class _ParentalControlPageState extends State<ParentalControlPage> {
  bool cargando = true;
  bool guardando = false;
  bool estaSupervisado = false;
  String padresTexto = '';
  List<LinkedChild> hijos = [];
  String? error;

  @override
  void initState() {
    super.initState();
    cargar();
  }

  Future<void> cargar() async {
    setState(() {
      cargando = true;
      error = null;
    });
    try {
      await ParentalService.sincronizarRestricciones();
      final sup = await ParentalService.estaSupervisado();
      final padres = await ParentalService.obtenerPadresTexto();
      final lista = await ParentalService.obtenerHijosVinculados();
      if (!mounted) return;
      setState(() {
        estaSupervisado = sup;
        padresTexto = padres;
        hijos = lista;
        cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        cargando = false;
        error = 'No se pudo cargar Control Parental: $e';
      });
    }
  }

  void _mostrarAviso(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _abrirDialogoVincularHijo() async {
    final emailCtrl = TextEditingController();
    final aliasCtrl = TextEditingController();
    String? errorLocal;
    bool enviando = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          backgroundColor: Colores.nocheClara,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: Colores.cian, width: 1.5),
          ),
          title: Text('VINCULAR CUENTA DE HIJO', style: hud(10, color: Colores.cian)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ingresa el correo de la cuenta InfocusMind de tu hijo/a para gestionar qué aplicaciones tiene bloqueadas.',
                style: TextStyle(color: Colores.luna, fontSize: 12, height: 1.35),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Correo de InfocusMind del hijo',
                  hintText: 'ejemplo@correo.com',
                  prefixIcon: Icon(Icons.email_outlined, size: 18),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: aliasCtrl,
                style: const TextStyle(color: Colors.white, fontSize: 13),
                decoration: const InputDecoration(
                  labelText: 'Nombre o alias (opcional)',
                  hintText: 'Ej. Mateo, Sofía',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 18),
                ),
              ),
              if (errorLocal != null) ...[
                const SizedBox(height: 10),
                Text(
                  errorLocal!,
                  style: const TextStyle(color: Colores.coral, fontSize: 11.5),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: enviando ? null : () => Navigator.pop(ctx),
              child: const Text('Cancelar', style: TextStyle(color: Colores.tenue)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colores.cian,
                foregroundColor: Colores.noche,
              ),
              onPressed: enviando
                  ? null
                  : () async {
                      final email = emailCtrl.text.trim();
                      if (email.isEmpty || !email.contains('@')) {
                        setModalState(() => errorLocal = 'Ingresa un correo válido.');
                        return;
                      }
                      setModalState(() {
                        enviando = true;
                        errorLocal = null;
                      });
                      try {
                        await ParentalService.vincularHijo(
                          email,
                          alias: aliasCtrl.text.trim(),
                        );
                        if (!ctx.mounted) return;
                        Navigator.pop(ctx);
                        _mostrarAviso('Cuenta vinculada correctamente.');
                        cargar();
                      } on DioException catch (e) {
                        final msg = (e.response?.data is Map)
                            ? (e.response!.data['error']?.toString() ?? 'Error al vincular')
                            : 'Error de conexión';
                        setModalState(() {
                          enviando = false;
                          errorLocal = msg;
                        });
                      } catch (e) {
                        setModalState(() {
                          enviando = false;
                          errorLocal = 'Error: $e';
                        });
                      }
                    },
              child: enviando
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Vincular', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _abrirGestorAppsHijo(LinkedChild hijo) async {
    final seleccionadas = <String, String>{
      for (final a in hijo.blockedApps) a.packageName: a.appName,
    };
    final busquedaCtrl = TextEditingController();
    final manualPkgCtrl = TextEditingController();
    String filtro = '';

    // Apps sugeridas si el dispositivo del hijo aún no ha sincronizado sus apps instaladas
    final presets = <ParentalAppItem>[
      ParentalAppItem(packageName: 'com.zhiliaoapp.musically', appName: 'TikTok'),
      ParentalAppItem(packageName: 'com.instagram.android', appName: 'Instagram'),
      ParentalAppItem(packageName: 'com.facebook.katana', appName: 'Facebook'),
      ParentalAppItem(packageName: 'com.google.android.youtube', appName: 'YouTube'),
      ParentalAppItem(packageName: 'com.roblox.client', appName: 'Roblox'),
      ParentalAppItem(packageName: 'com.dts.freefireth', appName: 'Free Fire'),
      ParentalAppItem(packageName: 'com.whatsapp', appName: 'WhatsApp'),
      ParentalAppItem(packageName: 'com.discord', appName: 'Discord'),
      ParentalAppItem(packageName: 'com.twitter.android', appName: 'X (Twitter)'),
    ];

    final Map<String, ParentalAppItem> catalogo = {};
    for (final a in hijo.installedApps) {
      catalogo[a.packageName] = a;
    }
    for (final a in hijo.blockedApps) {
      catalogo.putIfAbsent(a.packageName, () => a);
    }
    if (hijo.installedApps.isEmpty) {
      for (final a in presets) {
        catalogo.putIfAbsent(a.packageName, () => a);
      }
    }

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colores.noche,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final listaOrdenada = catalogo.values.toList()
            ..sort((a, b) => a.appName.toLowerCase().compareTo(b.appName.toLowerCase()));
          final filtrada = listaOrdenada.where((a) {
            if (filtro.isEmpty) return true;
            return a.appName.toLowerCase().contains(filtro) ||
                a.packageName.toLowerCase().contains(filtro);
          }).toList();

          return DraggableScrollableSheet(
            initialChildSize: 0.86,
            minChildSize: 0.55,
            maxChildSize: 0.95,
            expand: false,
            builder: (ctx, scrollCtrl) => Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                14,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 14,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.admin_panel_settings_rounded, color: Colores.sol, size: 22),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BLOQUEAR APPS A ${hijo.alias.toUpperCase()}',
                              style: hud(9.5, color: Colores.sol),
                            ),
                            Text(
                              hijo.email,
                              style: const TextStyle(color: Colores.tenue, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${seleccionadas.length} bloqueadas',
                        style: const TextStyle(
                          color: Colores.coral,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (hijo.installedApps.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: Colores.sol.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colores.sol.withValues(alpha: 0.5)),
                      ),
                      child: const Text(
                        'Mostrando apps populares porque el dispositivo de tu hijo/a aún no ha sincronizado su lista completa (se sincroniza automáticamente al abrir InfocusMind en su teléfono).',
                        style: TextStyle(color: Colores.luna, fontSize: 11, height: 1.3),
                      ),
                    ),
                  TextField(
                    controller: busquedaCtrl,
                    onChanged: (v) => setSheetState(() => filtro = v.trim().toLowerCase()),
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'Buscar aplicación...',
                      prefixIcon: Icon(Icons.search_rounded, size: 18),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: manualPkgCtrl,
                          style: const TextStyle(fontSize: 12),
                          decoration: const InputDecoration(
                            isDense: true,
                            hintText: 'Agregar paquete manual (ej. com.netflix.mediaclient)',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () {
                          final pkg = manualPkgCtrl.text.trim();
                          if (pkg.isEmpty || !pkg.contains('.')) return;
                          setSheetState(() {
                            catalogo[pkg] = ParentalAppItem(packageName: pkg, appName: pkg);
                            seleccionadas[pkg] = pkg;
                            manualPkgCtrl.clear();
                          });
                        },
                        child: const Text('Añadir'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.builder(
                      controller: scrollCtrl,
                      itemCount: filtrada.length,
                      itemBuilder: (ctx, i) {
                        final app = filtrada[i];
                        final marcada = seleccionadas.containsKey(app.packageName);
                        return CheckboxListTile(
                          dense: true,
                          value: marcada,
                          activeColor: Colores.coral,
                          title: Text(
                            app.appName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          subtitle: Text(
                            app.packageName,
                            style: const TextStyle(color: Colores.tenue, fontSize: 10),
                          ),
                          onChanged: (v) {
                            setSheetState(() {
                              if (v == true) {
                                seleccionadas[app.packageName] = app.appName;
                              } else {
                                seleccionadas.remove(app.packageName);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colores.coral,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    onPressed: guardando
                        ? null
                        : () async {
                            setState(() => guardando = true);
                            try {
                              final lista = seleccionadas.entries
                                  .map((e) => ParentalAppItem(
                                        packageName: e.key,
                                        appName: e.value,
                                      ))
                                  .toList();
                              await ParentalService.guardarAppsBloqueadasHijo(
                                hijo.childId,
                                lista,
                              );
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx);
                              _mostrarAviso(
                                'Bloqueos actualizados para ${hijo.alias} (${lista.length} apps).',
                              );
                              cargar();
                            } catch (e) {
                              _mostrarAviso('Error guardando bloqueos: $e');
                            } finally {
                              if (mounted) setState(() => guardando = false);
                            }
                          },
                    icon: const Icon(Icons.save_rounded),
                    label: const Text(
                      'GUARDAR BLOQUEOS PARA EL HIJO',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _confirmarDesvincular(LinkedChild hijo) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colores.nocheClara,
        title: const Text('Desvincular cuenta', style: TextStyle(color: Colors.white)),
        content: Text(
          '¿Seguro que deseas desvincular la cuenta de ${hijo.alias} (${hijo.email})? Se eliminarán los bloqueos parentales aplicados desde tu cuenta.',
          style: const TextStyle(color: Colores.luna, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colores.coral),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Desvincular', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ParentalService.desvincularHijo(hijo.childId);
      _mostrarAviso('Cuenta desvinculada.');
      cargar();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colores.noche,
      appBar: AppBar(
        title: Text('CONTROL PARENTAL', style: hud(11, color: Colores.luna)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Actualizar',
            onPressed: cargar,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: Colores.cian,
        foregroundColor: Colores.noche,
        onPressed: _abrirDialogoVincularHijo,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Vincular hijo', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: cargando
          ? const Center(child: CircularProgressIndicator(color: Colores.cian))
          : RefreshIndicator(
              onRefresh: cargar,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
                children: [
                  if (estaSupervisado) ...[
                    TarjetaJuego(
                      borde: Colores.sol,
                      child: Row(
                        children: [
                          const Icon(Icons.shield_rounded, color: Colores.sol, size: 24),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Esta cuenta está supervisada por Control Parental ($padresTexto). Las apps bloqueadas por tus padres no pueden desbloquearse desde aquí.',
                              style: const TextStyle(color: Colores.luna, fontSize: 12, height: 1.35),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                  TarjetaJuego(
                    borde: Colores.cian,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.family_restroom_rounded, color: Colores.cian, size: 22),
                            const SizedBox(width: 8),
                            Text('GESTIÓN FAMILIAR', style: hud(9.5, color: Colores.cian)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Conecta las cuentas InfocusMind de tus hijos para bloquear aplicaciones distractoras de forma remota en sus teléfonos durante el estudio y en el Modo Launcher.',
                          style: TextStyle(color: Colores.luna, fontSize: 12.5, height: 1.35),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (error != null)
                    Text(error!, style: const TextStyle(color: Colores.coral)),
                  if (hijos.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 30),
                      child: Column(
                        children: [
                          Icon(
                            Icons.supervised_user_circle_outlined,
                            size: 64,
                            color: Colores.tenue.withValues(alpha: 0.5),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Aún no has vinculado ninguna cuenta de hijo.',
                            style: TextStyle(color: Colores.tenue, fontSize: 14),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Toca "Vincular hijo" abajo para conectar su correo de InfocusMind.',
                            style: TextStyle(color: Colores.tenue, fontSize: 12),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                  else
                    for (final hijo in hijos)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: TarjetaJuego(
                          borde: Colores.bordeBrillante,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: Colores.violeta.withValues(alpha: 0.25),
                                    child: Text(
                                      hijo.alias.isNotEmpty
                                          ? hijo.alias[0].toUpperCase()
                                          : 'H',
                                      style: const TextStyle(
                                        color: Colores.lila,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          hijo.alias,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15,
                                          ),
                                        ),
                                        Text(
                                          hijo.email,
                                          style: const TextStyle(
                                            color: Colores.tenue,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.link_off_rounded, color: Colores.coral),
                                    tooltip: 'Desvincular',
                                    onPressed: () => _confirmarDesvincular(hijo),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                '${hijo.blockedApps.length} aplicaciones bloqueadas  •  ${hijo.installedApps.length} apps detectadas en su teléfono',
                                style: const TextStyle(color: Colores.tenue, fontSize: 11.5),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colores.coral,
                                    foregroundColor: Colors.white,
                                  ),
                                  onPressed: () => _abrirGestorAppsHijo(hijo),
                                  icon: const Icon(Icons.block_rounded, size: 18),
                                  label: const Text(
                                    'Configurar Apps Bloqueadas',
                                    style: TextStyle(fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
    );
  }
}
