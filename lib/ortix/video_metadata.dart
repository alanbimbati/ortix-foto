import 'package:aves/services/common/channel.dart';
import 'package:aves/services/common/services.dart';
import 'package:aves_model/aves_model.dart';
import 'package:aves_video/aves_video.dart';
import 'package:flutter/services.dart';

// video metadata read by the Android platform,
// instead of a bundled native media library
class PlatformVideoMetadataFetcher extends AvesVideoMetadataFetcher {
  static const _platform = AvesMethodChannel('it.ortix.foto/video');

  @override
  void init() {}

  @override
  Future<Map<String, Object?>> getMetadata({required String uri, required String mimeType}) async {
    try {
      final result = await _platform.invokeMethod('getMetadata', <String, Object?>{
        'uri': uri,
      });
      if (result != null) return (result as Map).cast<String, Object?>();
    } on PlatformException catch (e, stack) {
      await reportService.recordError(e, stack);
    }
    return {};
  }

  @override
  Future<(int, int?)> computeSlowMotionFactorAndDuration({required String uri, required String mimeType}) async {
    final fields = await getMetadata(uri: uri, mimeType: mimeType);
    final streams = (fields[Keys.streams] as List?)?.cast<Map>() ?? [];
    final playbackFps = streams.map((v) => v[Keys.fps]).whereType<num>().firstOrNull?.toDouble();
    final captureFps = double.tryParse('${fields[Keys.androidCaptureFramerate]}');
    final durationMicros = fields[Keys.durationMicros] as num?;
    return slowMotion(playbackFps: playbackFps, captureFps: captureFps, durationMicros: durationMicros);
  }

  static (int, int?) slowMotion({double? playbackFps, double? captureFps, num? durationMicros}) {
    if (playbackFps == null || playbackFps <= 0 || captureFps == null) return (1, null);
    final factor = (captureFps / playbackFps).round();
    if (factor <= 1) return (1, null);
    return (factor, durationMicros != null ? (durationMicros / 1000 / factor).round() : null);
  }
}
