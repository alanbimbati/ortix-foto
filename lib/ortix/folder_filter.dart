import 'package:aves/model/settings/settings.dart';
import 'package:aves/utils/android_file_utils.dart';

/// Quali cartelle guarda Ortix Foto. Stesse regole di `FiltroCartelle.kt`, che le applica già
/// nella richiesta al Media Store.
class FolderFilter {
  final List<String> roots;

  new(Iterable<String> roots) : roots = roots.map(_withSlash).where((v) => v.length > 1).toSet().toList();

  /// DCIM, Pictures e Ortix/Foto di ogni memoria, più le cartelle aggiunte nelle impostazioni.
  factory current() => FolderFilter([...currentDefaults(), ...settings.extraFolders]);

  static const List<String> defaultNames = [
    AndroidFileUtils.standardDirDcim,
    AndroidFileUtils.standardDirPictures,
    // qui Ortix mette gli album ricevuti dagli altri dispositivi
    'Ortix/Foto',
  ];

  static List<String> defaults(Iterable<String> volumePaths) => [
    for (final volume in volumePaths)
      for (final name in defaultNames) '${_withSlash(volume)}$name',
  ];

  static List<String> currentDefaults() => defaults(androidFileUtils.storageVolumes.map((v) => v.path));

  /// Per sapere se un file esiste ancora ovunque sia, anche nella cartella provvisoria
  /// in cui certe fotocamere lo tengono mentre lo scrivono.
  static const List<String> anywhere = ['/storage', '/data', '/mnt'];

  static String _withSlash(String path) => '${path.trim().replaceFirst(RegExp(r'/+$'), '')}/';

  bool accepts(String? path) {
    if (path == null) return false;
    final lower = path.toLowerCase();
    return roots.any((root) => lower.startsWith(root.toLowerCase())) && !isIgnored(path);
  }

  bool acceptsDirectory(String? directory) => directory != null && accepts('${_withSlash(directory)}x');

  /// Copie vecchie e file a metà di Syncthing.
  static bool isIgnored(String path) {
    final parts = path.toLowerCase().split('/');
    return parts.take(parts.length - 1).any((v) => v == '.stversions' || v == '.stfolder') || parts.any((v) => v.startsWith('.syncthing.') || v.startsWith('~syncthing~'));
  }
}
