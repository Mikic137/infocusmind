import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'api_client.dart';
import 'usage_service.dart';

class ParentalAppItem {
  final String packageName;
  final String appName;

  ParentalAppItem({required this.packageName, required this.appName});

  factory ParentalAppItem.fromMap(Map<dynamic, dynamic> map) {
    final pkg = (map['package_name'] ?? map['package'] ?? '').toString();
    final name = (map['app_name'] ?? map['name'] ?? pkg).toString();
    return ParentalAppItem(packageName: pkg, appName: name);
  }

  Map<String, String> toJson() => {
        'package_name': packageName,
        'app_name': appName,
      };
}

class LinkedChild {
  final int childId;
  final String email;
  final String alias;
  final List<ParentalAppItem> installedApps;
  final List<ParentalAppItem> blockedApps;

  LinkedChild({
    required this.childId,
    required this.email,
    required this.alias,
    required this.installedApps,
    required this.blockedApps,
  });

  factory LinkedChild.fromMap(Map<dynamic, dynamic> map) {
    final installedRaw = (map['installed_apps'] as List?) ?? [];
    final blockedRaw = (map['blocked_apps'] as List?) ?? [];
    return LinkedChild(
      childId: (map['child_id'] as num?)?.toInt() ?? 0,
      email: (map['email'] ?? '').toString(),
      alias: (map['alias'] ?? '').toString(),
      installedApps: installedRaw
          .whereType<Map>()
          .map((e) => ParentalAppItem.fromMap(e))
          .where((a) => a.packageName.isNotEmpty)
          .toList(),
      blockedApps: blockedRaw
          .whereType<Map>()
          .map((e) => ParentalAppItem.fromMap(e))
          .where((a) => a.packageName.isNotEmpty)
          .toList(),
    );
  }
}

class ParentalService {
  static const _almacen = FlutterSecureStorage();
  static const _claveSupervisado = 'parental_is_supervised';
  static const _clavePadres = 'parental_parents_emails';

  static Future<List<LinkedChild>> obtenerHijosVinculados() async {
    final r = await dio.get('/parental/children');
    final lista = (r.data['children'] as List?) ?? [];
    return lista.whereType<Map>().map((e) => LinkedChild.fromMap(e)).toList();
  }

  static Future<void> vincularHijo(String email, {String alias = ''}) async {
    await dio.post('/parental/children/link', data: {
      'email': email.trim(),
      'alias': alias.trim(),
    });
  }

  static Future<void> desvincularHijo(int childId) async {
    await dio.delete('/parental/children/$childId');
  }

  static Future<void> guardarAppsBloqueadasHijo(
    int childId,
    List<ParentalAppItem> apps,
  ) async {
    await dio.put('/parental/children/$childId/blocked-apps', data: {
      'apps': apps.map((a) => a.toJson()).toList(),
    });
  }

  /// Envía la lista de apps instaladas de este dispositivo al servidor para que un padre pueda gestionarlas
  static Future<void> sincronizarMisAppsInstaladas() async {
    try {
      final apps = await UsageService.obtenerAppsInstaladas();
      if (apps.isEmpty) return;
      await dio.post('/parental/my-apps', data: {
        'apps': [
          for (final a in apps) {'package': a.package, 'name': a.name}
        ],
      });
    } catch (_) {}
  }

  /// Descarga las restricciones parentales asignadas a esta cuenta y las aplica localmente
  static Future<bool> sincronizarRestricciones() async {
    try {
      final r = await dio.get('/parental/my-restrictions');
      if (r.statusCode == 200 && r.data is Map) {
        final data = r.data as Map;
        final supervisado = data['is_supervised'] == true;
        final padres = ((data['parents'] as List?) ?? [])
            .map((e) => e.toString())
            .toList();
        final bloqueadasRaw = (data['blocked_apps'] as List?) ?? [];
        final paquetes = bloqueadasRaw
            .whereType<Map>()
            .map((e) => (e['package_name'] ?? '').toString())
            .where((p) => p.isNotEmpty)
            .toList();

        await UsageService.guardarAppsBloqueadasParentales(paquetes);
        await _almacen.write(
          key: _claveSupervisado,
          value: supervisado ? 'true' : 'false',
        );
        await _almacen.write(
          key: _clavePadres,
          value: padres.join(', '),
        );
        return supervisado;
      }
    } catch (_) {}
    return false;
  }

  static Future<bool> estaSupervisado() async {
    final v = await _almacen.read(key: _claveSupervisado);
    return v == 'true';
  }

  static Future<String> obtenerPadresTexto() async {
    return (await _almacen.read(key: _clavePadres)) ?? '';
  }
}
