import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AppUso {
  final String package;
  final String name;
  final int seconds;
  AppUso({required this.package, required this.name, required this.seconds});

  factory AppUso.fromMap(Map<dynamic, dynamic> map) {
    return AppUso(
      package: (map['package'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
      seconds: (map['seconds'] as num?)?.toInt() ?? 0,
    );
  }
}

class AppInfo {
  final String package;
  final String name;
  AppInfo({required this.package, required this.name});

  factory AppInfo.fromMap(Map<dynamic, dynamic> map) {
    return AppInfo(
      package: (map['package'] ?? '').toString(),
      name: (map['name'] ?? '').toString(),
    );
  }
}

class UsageService {
  static const _canal = MethodChannel('com.infocusmind.mobile/usage');
  static const _almacen = FlutterSecureStorage();
  static const _claveDistractoras = 'apps_distractoras';
  static const _claveUtiles = 'apps_utiles';
  static const _claveBloqueadasParentales = 'apps_bloqueadas_parentales';
  static const _claveHistorialDistracciones = 'historial_distracciones';
  static const _claveDominiosBloqueados = 'dominios_bloqueados';

  static const List<String> dominiosPredeterminados = [
    // YouTube y todas sus variantes móviles
    'youtube.com',
    'm.youtube.com',
    'www.youtube.com',
    'youtu.be',
    'music.youtube.com',
    'youtube-nocookie.com',
    // TikTok
    'tiktok.com',
    'm.tiktok.com',
    'www.tiktok.com',
    'vm.tiktok.com',
    // Instagram y Facebook
    'instagram.com',
    'm.instagram.com',
    'www.instagram.com',
    'facebook.com',
    'm.facebook.com',
    'web.facebook.com',
    'touch.facebook.com',
    'fb.com',
    // Twitter / X
    'twitter.com',
    'm.twitter.com',
    'mobile.twitter.com',
    'x.com',
    'mobile.x.com',
    // Redes, streaming y foros
    'reddit.com',
    'm.reddit.com',
    'twitch.tv',
    'm.twitch.tv',
    'discord.com',
    'netflix.com',
    // Juegos web
    'roblox.com',
    'poki.com',
    'friv.com',
    'cuevana.pro',
    'animeflv.net',
  ];

  /// Normaliza cualquier URL o dominio quitando protocolos, subdominios comunes (m., www., web.) y rutas.
  static String normalizarDominioBase(String dominio) {
    var dom = dominio.toLowerCase().trim();
    if (dom.startsWith('http://')) dom = dom.substring(7);
    if (dom.startsWith('https://')) dom = dom.substring(8);
    dom = dom.split('/')[0].split('?')[0].split('#')[0].split(':')[0].trim();
    if (dom.startsWith('www.')) dom = dom.substring(4);
    if (dom.startsWith('m.')) dom = dom.substring(2);
    if (dom.startsWith('mobile.')) dom = dom.substring(7);
    if (dom.startsWith('web.')) dom = dom.substring(4);
    if (dom.startsWith('touch.')) dom = dom.substring(6);
    return dom;
  }

  /// Genera automáticamente todas las variantes móviles y de subdominio conocidas para un dominio
  static List<String> generarVariantesSubdominios(String dominioBase) {
    final base = normalizarDominioBase(dominioBase);
    if (base.isEmpty || !base.contains('.')) return [];

    final lista = <String>{
      base,
      'm.$base',
      'www.$base',
      'mobile.$base',
      'web.$base',
    };

    if (base.contains('youtube') || base == 'youtu.be') {
      lista.addAll([
        'youtube.com',
        'm.youtube.com',
        'www.youtube.com',
        'youtu.be',
        'music.youtube.com',
        'youtube-nocookie.com',
      ]);
    } else if (base.contains('tiktok')) {
      lista.addAll([
        'tiktok.com',
        'm.tiktok.com',
        'www.tiktok.com',
        'vm.tiktok.com',
      ]);
    } else if (base.contains('facebook') || base == 'fb.com') {
      lista.addAll([
        'facebook.com',
        'm.facebook.com',
        'web.facebook.com',
        'touch.facebook.com',
        'fb.com',
        'm.fb.com',
      ]);
    } else if (base.contains('instagram')) {
      lista.addAll([
        'instagram.com',
        'm.instagram.com',
        'www.instagram.com',
      ]);
    } else if (base.contains('twitter') || base == 'x.com') {
      lista.addAll([
        'twitter.com',
        'm.twitter.com',
        'mobile.twitter.com',
        'x.com',
        'mobile.x.com',
      ]);
    }

    return lista.toList();
  }

  /// Obtiene la lista de sitios web y dominios bloqueados para el estudio
  static Future<List<String>> obtenerDominiosBloqueados() async {
    try {
      final raw = await _almacen.read(key: _claveDominiosBloqueados);
      if (raw == null || raw.isEmpty) return List.from(dominiosPredeterminados);
      final List<dynamic> lista = jsonDecode(raw);
      final resultado = lista.map((e) => e.toString().toLowerCase().trim()).toList();
      // Aseguramos que siempre contenga variantes móviles esenciales como m.youtube.com
      if (!resultado.contains('m.youtube.com')) {
        resultado.addAll(['m.youtube.com', 'youtu.be', 'm.tiktok.com', 'm.instagram.com']);
        await guardarDominiosBloqueados(resultado);
      }
      return resultado;
    } catch (_) {
      return List.from(dominiosPredeterminados);
    }
  }

  /// Guarda la lista actualizada de dominios bloqueados
  static Future<void> guardarDominiosBloqueados(List<String> dominios) async {
    await _almacen.write(key: _claveDominiosBloqueados, value: jsonEncode(dominios));
  }

  /// Añade un nuevo dominio al bloqueador junto con todas sus variantes móviles (m., www., youtu.be, etc.)
  static Future<String?> agregarDominioBloqueado(String dominio) async {
    final base = normalizarDominioBase(dominio);
    if (base.isEmpty || !base.contains('.')) return null;

    final actuales = await obtenerDominiosBloqueados();
    final variantes = generarVariantesSubdominios(base);

    bool modificado = false;
    for (final v in variantes) {
      if (!actuales.contains(v)) {
        actuales.add(v);
        modificado = true;
      }
    }
    if (modificado) {
      await guardarDominiosBloqueados(actuales);
    }
    return base;
  }

  /// Elimina un dominio y todas sus variantes móviles de la lista negra
  static Future<void> eliminarDominioBloqueado(String dominio) async {
    final base = normalizarDominioBase(dominio);
    final actuales = await obtenerDominiosBloqueados();
    final variantes = generarVariantesSubdominios(base).toSet();
    variantes.add(dominio.toLowerCase().trim());

    actuales.removeWhere((d) => variantes.contains(d) || normalizarDominioBase(d) == base);
    await guardarDominiosBloqueados(actuales);
  }

  /// Restablece los dominios a los predeterminados de fábrica (incluyendo m.youtube.com y móviles)
  static Future<void> restablecerDominiosPredeterminados() async {
    await guardarDominiosBloqueados(dominiosPredeterminados);
  }

  /// Comprueba si una URL o host coincide con un dominio bloqueado (considerando subdominios como m., www., etc.)
  static bool coincideConDominioBloqueado(String urlOTexto, List<String> dominiosBloqueados) {
    final limpio = urlOTexto.toLowerCase().trim();
    final base = normalizarDominioBase(limpio);
    for (final d in dominiosBloqueados) {
      final baseD = normalizarDominioBase(d);
      if (limpio.contains(baseD) || base == baseD || limpio.endsWith('.$baseD')) {
        return true;
      }
    }
    return false;
  }

  /// Abre cualquier URL en el navegador del teléfono (ej. para descargar APK o Aptoide).
  static Future<void> abrirUrl(String url) async {
    try {
      await _canal.invokeMethod('openUrl', {'url': url});
    } catch (e) {
      debugPrint('Error al abrir URL $url: $e');
    }
  }

  /// Comprueba si el usuario ya concedió el permiso de "Acceso a datos de uso".
  static Future<bool> tienePermiso() async {
    try {
      final res = await _canal.invokeMethod<bool>('hasUsagePermission');
      return res ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error al verificar permiso de uso: $e');
      return false;
    }
  }

  /// Abre la pantalla del sistema de Android para activar el permiso.
  static Future<void> abrirAjustes() async {
    try {
      await _canal.invokeMethod('openUsageSettings');
    } on PlatformException catch (e) {
      debugPrint('Error al abrir ajustes de uso: $e');
    }
  }

  /// Obtiene la lista de apps usadas y sus segundos entre dos instantes de tiempo.
  static Future<List<AppUso>> obtenerUso(DateTime inicio, DateTime fin) async {
    try {
      final res = await _canal.invokeListMethod<Map<dynamic, dynamic>>(
        'getUsageDuring',
        {
          'startTime': inicio.millisecondsSinceEpoch,
          'endTime': fin.millisecondsSinceEpoch,
        },
      );
      if (res == null) return [];
      return res.map((m) => AppUso.fromMap(m)).toList();
    } on PlatformException catch (e) {
      debugPrint('Error al obtener uso de apps: $e');
      return [];
    }
  }

  /// Obtiene la lista de apps que se pueden abrir en el teléfono.
  static Future<List<AppInfo>> obtenerAppsInstaladas() async {
    try {
      final res = await _canal.invokeListMethod<Map<dynamic, dynamic>>('getInstalledApps');
      if (res == null) return [];
      return res.map((m) => AppInfo.fromMap(m)).toList();
    } on PlatformException catch (e) {
      debugPrint('Error al obtener apps instaladas: $e');
      return [];
    }
  }

  /// Carga los paquetes bloqueados remotamente por Control Parental.
  static Future<List<String>> obtenerAppsBloqueadasParentales() async {
    final raw = await _almacen.read(key: _claveBloqueadasParentales);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => e.toString()).toList();
    } catch (_) {
      return [];
    }
  }

  /// Guarda los paquetes bloqueados remotamente por Control Parental.
  static Future<void> guardarAppsBloqueadasParentales(List<String> paquetes) async {
    await _almacen.write(key: _claveBloqueadasParentales, value: jsonEncode(paquetes));
  }

  /// Carga los identificadores de paquetes marcados como distracciones por el usuario o por Control Parental.
  static Future<List<String>> obtenerAppsDistractoras() async {
    final parentales = await obtenerAppsBloqueadasParentales();
    final raw = await _almacen.read(key: _claveDistractoras);
    List<String> locales = [];
    if (raw != null && raw.isNotEmpty) {
      try {
        final list = jsonDecode(raw) as List;
        locales = list.map((e) => e.toString()).toList();
      } catch (_) {}
    }
    return {...locales, ...parentales}.toList();
  }

  /// Guarda la lista de paquetes marcados como distracciones.
  static Future<void> guardarAppsDistractoras(List<String> paquetes) async {
    await _almacen.write(key: _claveDistractoras, value: jsonEncode(paquetes));
  }

  /// Carga los paquetes seleccionados explícitamente como "Herramientas Útiles" para el Launcher de foco.
  static Future<List<String>> obtenerAppsUtiles() async {
    final raw = await _almacen.read(key: _claveUtiles);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => e.toString()).toList();
    } catch (_) {
      return [];
    }
  }

  /// Guarda los paquetes seleccionados como "Herramientas Útiles" para el Launcher de foco.
  static Future<void> guardarAppsUtiles(List<String> paquetes) async {
    await _almacen.write(key: _claveUtiles, value: jsonEncode(paquetes));
  }

  /// Devuelve las aplicaciones que se mostrarán en el Launcher durante el Modo Focus:
  /// - Siempre excluye las apps bloqueadas por Control Parental.
  /// - Si el usuario seleccionó "Apps útiles", muestra esas apps (excepto las bloqueadas por padres).
  /// - Si no seleccionó útiles, muestra todas las apps instaladas MENOS las distractoras.
  static Future<List<AppInfo>> obtenerAppsPermitidasParaLauncher() async {
    final todas = await obtenerAppsInstaladas();
    final parentales = (await obtenerAppsBloqueadasParentales()).toSet();
    final utiles = (await obtenerAppsUtiles()).toSet();
    if (utiles.isNotEmpty) {
      return todas
          .where((a) => utiles.contains(a.package) && !parentales.contains(a.package))
          .toList();
    }
    final distractoras = (await obtenerAppsDistractoras()).toSet();
    return todas
        .where((a) => !distractoras.contains(a.package) && !parentales.contains(a.package))
        .toList();
  }

  /// Registra localmente las aplicaciones que se usaron como distracción durante una sesión.
  static Future<void> registrarDistraccionLocal(List<AppUso> distracciones) async {
    if (distracciones.isEmpty) return;
    try {
      final raw = await _almacen.read(key: _claveHistorialDistracciones);
      final List<dynamic> actual = raw != null && raw.isNotEmpty ? jsonDecode(raw) : [];
      final ahora = DateTime.now().toIso8601String();
      for (final d in distracciones) {
        actual.add({
          'package': d.package,
          'name': d.name,
          'seconds': d.seconds,
          'date': ahora,
        });
      }
      // Guardar máximo últimos 100 registros
      final recortado = actual.length > 100 ? actual.sublist(actual.length - 100) : actual;
      await _almacen.write(key: _claveHistorialDistracciones, value: jsonEncode(recortado));
    } catch (e) {
      debugPrint('Error guardando distracciones locales: $e');
    }
  }

  /// Obtiene un resumen consolidado de las distracciones registradas en el dispositivo.
  static Future<List<Map<String, dynamic>>> obtenerDistraccionesLocales() async {
    try {
      final raw = await _almacen.read(key: _claveHistorialDistracciones);
      if (raw == null || raw.isEmpty) return [];
      final List<dynamic> lista = jsonDecode(raw);
      final mapa = <String, Map<String, dynamic>>{};
      for (final item in lista) {
        final pkg = item['package']?.toString() ?? '';
        final nom = item['name']?.toString() ?? pkg;
        final segs = (item['seconds'] as num?)?.toInt() ?? 0;
        if (pkg.isEmpty || segs <= 0) continue;
        if (!mapa.containsKey(pkg)) {
          mapa[pkg] = {'package': pkg, 'name': nom, 'seconds': 0, 'count': 0};
        }
        mapa[pkg]!['seconds'] = (mapa[pkg]!['seconds'] as int) + segs;
        mapa[pkg]!['count'] = (mapa[pkg]!['count'] as int) + 1;
      }
      final res = mapa.values.toList();
      res.sort((a, b) => (b['seconds'] as int).compareTo(a['seconds'] as int));
      return res;
    } catch (_) {
      return [];
    }
  }

  /// Muestra o actualiza la notificación persistente del temporizador de enfoque.
  static Future<void> mostrarNotificacion({
    required String titulo,
    required String tiempo,
  }) async {
    try {
      await _canal.invokeMethod('showFocusNotification', {
        'title': titulo,
        'time': tiempo,
      });
    } on PlatformException catch (e) {
      debugPrint('Error al mostrar notificación: $e');
    }
  }

  /// Cancela y retira la notificación persistente de enfoque.
  static Future<void> cancelarNotificacion() async {
    try {
      await _canal.invokeMethod('cancelFocusNotification');
    } on PlatformException catch (e) {
      debugPrint('Error al cancelar notificación: $e');
    }
  }

  /// Pide al sistema de Android que muestre el diálogo de "Permitir notificaciones" (Android 13+).
  static Future<void> solicitarPermisoNotificaciones() async {
    try {
      await _canal.invokeMethod('requestNotificationPermission');
    } on PlatformException catch (e) {
      debugPrint('Error solicitando permiso notificaciones: $e');
    }
  }

  /// Abre una aplicación del teléfono por su identificador de paquete.
  static Future<bool> abrirApp(String package) async {
    try {
      final res = await _canal.invokeMethod<bool>('launchApp', {'package': package});
      return res ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error al abrir app $package: $e');
      return false;
    }
  }

  /// Abre el selector nativo de Android para activar/desactivar InfocusMind como pantalla de inicio (Launcher).
  static Future<void> abrirSelectorLauncher() async {
    try {
      await _canal.invokeMethod('openHomeSettings');
    } on PlatformException catch (e) {
      debugPrint('Error al abrir selector de launcher: $e');
    }
  }

  /// Desactiva el modo Launcher de InfocusMind y restaura la pantalla de inicio habitual del celular.
  static Future<bool> desactivarLauncher() async {
    try {
      final res = await _canal.invokeMethod<bool>('disableLauncher');
      return res ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error al desactivar launcher: $e');
      return false;
    }
  }

  /// Abre directamente la pantalla de ajustes de "Aplicaciones predeterminadas" / "Pantalla de inicio" de Android.
  static Future<void> abrirAjustesAppsPredeterminadas() async {
    try {
      await _canal.invokeMethod('openDefaultAppsSettings');
    } on PlatformException catch (e) {
      debugPrint('Error al abrir ajustes de apps predeterminadas: $e');
    }
  }

  /// Inicia el reconocimiento de voz nativo (Interfaz Invisible) para dictar tareas o mensajes.
  static Future<String?> escucharVoz({String prompt = '¿Qué misión deseas crear?'}) async {
    try {
      final texto = await _canal.invokeMethod<String>('startSpeechToText', {'prompt': prompt});
      return texto;
    } on PlatformException catch (e) {
      debugPrint('Error en reconocimiento de voz: $e');
      return null;
    }
  }

  /// Callback para cuando el usuario presiona el botón Home físico o gestual de Android.
  static VoidCallback? onHomePressed;

  /// Inicializa la escucha de eventos provenientes del canal nativo.
  static void inicializarListeners() {
    _canal.setMethodCallHandler((call) async {
      if (call.method == 'onHomeButtonPressed') {
        onHomePressed?.call();
      }
    });
  }

  /// Comprueba si InfocusMind está configurado actualmente como el Launcher predeterminado en Android.
  static Future<bool> esLauncherPredeterminado() async {
    try {
      final res = await _canal.invokeMethod<bool>('isDefaultLauncher');
      return res ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error al verificar launcher predeterminado: $e');
      return false;
    }
  }

  /// Comprueba si la app fue abierta directamente desde el botón HOME del sistema.
  static Future<bool> fueIniciadoDesdeHome() async {
    try {
      final res = await _canal.invokeMethod<bool>('wasLaunchedFromHome');
      return res ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error al verificar origen de inicio: $e');
      return false;
    }
  }

  /// Obtiene la ruta del directorio de caché interno de la app para descargar archivos temporales.
  static Future<String?> obtenerRutaCache() async {
    try {
      return await _canal.invokeMethod<String>('getCacheDir');
    } on PlatformException catch (e) {
      debugPrint('Error al obtener directorio caché: $e');
      return null;
    }
  }

  /// Lanza el instalador nativo del sistema Android para actualizar la aplicación in-app.
  static Future<bool> instalarApk(String filePath) async {
    try {
      final res = await _canal.invokeMethod<bool>('installApk', {'filePath': filePath});
      return res ?? false;
    } on PlatformException catch (e) {
      debugPrint('Error al invocar instalación de APK: $e');
      return false;
    }
  }
}
