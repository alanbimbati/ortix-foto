import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:streams_channel/streams_channel.dart';

class const AvesMethodChannel(super.name) extends MethodChannel {
  static bool kDebug = false;

  @override
  Future<T?> invokeMethod<T>(String method, [arguments]) {
    if (kDebug) {
      debugPrint('$runtimeType platform call channel=$name method=$method arguments=$arguments');
    }
    return super.invokeMethod(method, arguments);
  }
}

class AvesStreamsChannel(super.name) extends StreamsChannel {
  @override
  Stream receiveBroadcastStream([arguments]) {
    if (AvesMethodChannel.kDebug) {
      debugPrint('$runtimeType platform call channel=$name arguments=$arguments');
    }
    return super.receiveBroadcastStream(arguments);
  }
}

class AvesChannels {
  static const metadataFetch = 'deckers.thibault/aves/metadata_fetch';

  static const _all = <MethodChannel>[
    AvesMethodChannel(metadataFetch),
  ];

  static MethodChannel byName(String name) => _all.firstWhere((v) => v.name == name);
}
