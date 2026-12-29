import 'dart:async';
import 'dart:collection';

import 'package:aves/model/settings/settings.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

enum SyncTint { verde, blu, arancio, rosso, grigio, tenue }

/// Quello che si sa di un file o di una cartella. I testi arrivano già pronti, con la stessa
/// logica di Ortix File: solo una copia confermata è verde.
class SyncInfo {
  final String state, icon, text;
  final SyncTint tint;
  final String? path, name, note, reason, limit, folder;
  final bool show;
  final List<SyncDevice> devices;

  new fromMap(Map map)
    : state = map['state'] as String,
      icon = map['icon'] as String,
      text = map['text'] as String,
      tint = _tint(map['tint']),
      path = map['path'] as String?,
      name = map['name'] as String?,
      note = map['note'] as String?,
      reason = map['reason'] as String?,
      limit = map['limit'] as String?,
      folder = map['folder'] as String?,
      show = map['show'] as bool? ?? false,
      devices = ((map['devices'] as List?) ?? []).map((v) => SyncDevice.fromMap(v as Map)).toList();

  static SyncTint _tint(Object? name) => SyncTint.values.firstWhere((v) => v.name == (name as String?)?.toLowerCase(), orElse: () => SyncTint.grigio);
}

class SyncDevice {
  final String name;
  final String? text;
  final SyncTint tint;
  final double fill;
  final bool connected, paused;
  final DateTime? lastSeen;

  new fromMap(Map map)
    : name = map['name'] as String,
      text = map['text'] as String?,
      tint = SyncInfo._tint(map['tint']),
      fill = (map['fill'] as num?)?.toDouble() ?? 0,
      connected = map['connected'] as bool? ?? false,
      paused = map['paused'] as bool? ?? false,
      lastSeen = _date(map['lastSeen']);

  static DateTime? _date(Object? millis) => millis is int && millis > 0 ? DateTime.fromMillisecondsSinceEpoch(millis) : null;
}

class SyncOverview {
  final bool configured, installed, hasError;
  final String state, title;
  final String? detail, limit, url, certificate;
  final List<SyncInfo> folders;
  final List<SyncDevice> devices;

  new fromMap(Map map)
    : configured = map['configured'] as bool? ?? false,
      installed = map['installed'] as bool? ?? false,
      hasError = map['hasError'] as bool? ?? false,
      state = map['state'] as String,
      title = map['title'] as String,
      detail = map['detail'] as String?,
      limit = map['limit'] as String?,
      url = map['url'] as String?,
      certificate = map['certificate'] as String?,
      folders = ((map['folders'] as List?) ?? []).map((v) => SyncInfo.fromMap(v as Map)).toList(),
      devices = ((map['devices'] as List?) ?? []).map((v) => SyncDevice.fromMap(v as Map)).toList();
}

/// Quello che l'app Ortix sa della cartella assegnata a questa app. Non parla delle singole foto.
class OrtixStatus {
  final bool available;
  final String code, explanation;
  final String? path;

  /// Versione dell'app Ortix installata; null se non c'è.
  final String? version;
  final int conflicts, ignored;
  final List<OrtixDevice> devices;

  new fromMap(Map map)
    : available = map['available'] as bool? ?? false,
      code = map['code'] as String? ?? '',
      explanation = map['explanation'] as String? ?? '',
      path = map['path'] as String?,
      version = map['version'] as String?,
      conflicts = map['conflicts'] as int? ?? 0,
      ignored = map['ignored'] as int? ?? 0,
      devices = ((map['devices'] as List?) ?? []).map((v) => OrtixDevice.fromMap(v as Map)).toList();
}

class OrtixDevice {
  final String name;
  final bool connected, updated;

  new fromMap(Map map) : name = map['name'] as String, connected = map['connected'] as bool? ?? false, updated = map['updated'] as bool? ?? false;
}

class const SyncLinkResult({
  required final bool ok,
  final String? message,
  // Syncthing risponde senza HTTPS: serve un consenso prima di mandare la chiave
  final bool needsPlainHttp = false,
});

/// Avviso prima di eliminare o spostare. Con [disappears] qualcosa sparisce, o potrebbe sparire, dagli altri dispositivi.
class const SyncWarning(final String text, {required final bool disappears});

final SyncService syncService = SyncService();

/// Chiede lo stato alla parte Android. Notifica quando gli stati vanno riletti.
class SyncService with ChangeNotifier, WidgetsBindingObserver {
  static const _platform = MethodChannel('it.ortix.foto/sync');
  static const _events = EventChannel('it.ortix.foto/sync_eventi');
  static const _cacheSize = 3000;

  final LinkedHashMap<String, SyncInfo> _cache = .new();
  final Map<String, Future<SyncInfo?>> _pending = {};
  int _generation = 0;
  Future<OrtixStatus?>? _ortix;
  final Map<String, Future<String?>> _marks = {};
  bool? _italian;
  StreamSubscription? _subscription;
  bool _observing = false;

  static String _key(String path, bool directory, int? version) => '$directory|$version|$path';

  SyncInfo? cached(String path, {bool directory = false, int? version}) => _cache[_key(path, directory, version)];

  Future<SyncInfo?> status(String path, {bool directory = false, int? version}) {
    final key = _key(path, directory, version);
    final known = _cache[key];
    if (known != null) return SynchronousFuture(known);
    // le graffe servono: `whenComplete` aspetta il Future restituito, e qui sarebbe lui stesso
    return _pending[key] ??= _load(key, path, directory).whenComplete(() {
      _pending.remove(key);
    });
  }

  Future<SyncInfo?> _load(String key, String path, bool directory) async {
    final generation = _generation;
    final info = await details(path, directory: directory, detail: false);
    if (info != null && generation == _generation) {
      if (_cache.length >= _cacheSize) _cache.remove(_cache.keys.first);
      _cache[key] = info;
    }
    return info;
  }

  /// Con [detail] chiede anche l'elenco dei dispositivi, senza passare dalla memoria.
  Future<SyncInfo?> details(String path, {bool directory = false, bool detail = true}) async {
    _listen();
    try {
      final result = await _invoke('stato', {'path': path, 'directory': directory, 'detail': detail});
      return result == null ? null : SyncInfo.fromMap(result as Map);
    } on PlatformException catch (e) {
      debugPrint('sync status failed with code=${e.code}');
    } on MissingPluginException {
      // nelle prove senza Android
    }
    return null;
  }

  Future<SyncOverview?> overview() async {
    _listen();
    try {
      return SyncOverview.fromMap(await _invoke('quadro') as Map);
    } on PlatformException catch (e) {
      debugPrint('sync overview failed with code=${e.code}');
    }
    return null;
  }

  /// Si chiede una volta e vale finché Ortix non avvisa o si torna nell'app: la usano tutti gli album.
  Future<OrtixStatus?> ortix() {
    _listen();
    return _ortix ??= _readOrtix();
  }

  Future<OrtixStatus?> _readOrtix() async {
    try {
      return OrtixStatus.fromMap(await _invoke('centro') as Map);
    } on PlatformException catch (e) {
      debugPrint('ortix status failed with code=${e.code}');
    } on MissingPluginException {
      // nelle prove senza Android
    }
    return null;
  }

  /// La cartella sincronizzata da Syncthing che contiene [path], riconosciuta dal suo `.stfolder`.
  Future<String?> syncRoot(String path) {
    _listen();
    return _marks[path] ??= _readSyncRoot(path);
  }

  Future<String?> _readSyncRoot(String path) async {
    try {
      return await _invoke('segno', {'path': path}) as String?;
    } on PlatformException catch (e) {
      debugPrint('sync marker failed with code=${e.code}');
    } on MissingPluginException {
      // nelle prove senza Android
    }
    return null;
  }

  /// Apre in Ortix la scelta di con chi condividere la sua cartella ([share]), oppure la conferma
  /// della cartella, proponendo [path]: lì si scelgono anche i dispositivi.
  Future<bool> askOrtix({required bool share, String? path}) async => await _invoke(share ? 'centroCondividi' : 'centroCartella', {'path': path}) as bool? ?? false;

  Future<bool> openOrtix() async => await _invoke('centroApri') as bool? ?? false;

  /// Avviso da mostrare prima di eliminare o spostare; null se non riguarda altri dispositivi.
  /// [destination] è la cartella di arrivo di uno spostamento.
  Future<SyncWarning?> consequences(List<String> paths, {required bool moving, String? destination}) async {
    try {
      final result = await _invoke('conseguenze', {'paths': paths, 'moving': moving, 'destination': destination}) as Map?;
      return result == null ? null : SyncWarning(result['text'] as String, disappears: result['disappears'] as bool);
    } on PlatformException catch (e) {
      debugPrint('sync consequences failed with code=${e.code}');
      // non sapere non è «nessuna conseguenza»
      return SyncWarning(
        _italian == true
            ? 'Attenzione: non ho potuto controllare Syncthing. Se questi file sono sincronizzati, spariranno anche dagli altri dispositivi.'
            : 'Warning: I could not check Syncthing. If these files are synced, they will also disappear from the other devices.',
        disappears: true,
      );
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> recheck() async {
    await _invoke('ricontrolla');
    _reset();
  }

  Future<SyncLinkResult> linkFromClipboard({bool plainHttp = false}) => _link('collegaDaAppunti', {'senzaHttps': plainHttp});

  Future<SyncLinkResult> link({required String key, String? address, bool plainHttp = false}) => _link('collega', {'key': key, 'address': address, 'senzaHttps': plainHttp});

  Future<SyncLinkResult> linkFromExport(Uint8List bytes, {bool plainHttp = false}) => _link('collegaDaFile', {'bytes': bytes, 'senzaHttps': plainHttp});

  Future<SyncLinkResult> _link(String method, Map<String, Object?> arguments) async {
    try {
      final result = await _invoke(method, arguments) as Map;
      final ok = result['ok'] as bool;
      if (ok) _reset();
      return SyncLinkResult(ok: ok, message: result['message'] as String?, needsPlainHttp: result['senzaHttps'] as bool? ?? false);
    } on PlatformException catch (e) {
      return SyncLinkResult(ok: false, message: e.message);
    }
  }

  Future<void> unlink() async {
    await _invoke('scollega');
    _reset();
  }

  Future<bool> openSyncthing() async => await _invoke('apri') as bool? ?? false;

  Future<Object?> _invoke(String method, [Map<String, Object?>? arguments]) async {
    final italian = settings.resolvedLocale.languageCode == 'it';
    if (italian != _italian) {
      _italian = italian;
      _cache.clear();
      await _platform.invokeMethod('lingua', {'italiano': italian});
    }
    return await _platform.invokeMethod(method, arguments);
  }

  void _reset() {
    _generation++;
    _cache.clear();
    _pending.clear();
    _ortix = null;
    _marks.clear();
    notifyListeners();
  }

  // ascolta Syncthing solo con l'app in primo piano

  void _listen() {
    if (!_observing) {
      _observing = true;
      WidgetsBinding.instance.addObserver(this);
    }
    _subscription ??= _events.receiveBroadcastStream().listen((_) => _reset(), onError: (_) {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case .resumed:
        _reset();
        _listen();
      case .paused:
      case .detached:
        _subscription?.cancel();
        _subscription = null;
      default:
        break;
    }
  }
}
