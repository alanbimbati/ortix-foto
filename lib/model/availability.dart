import 'package:aves/services/common/services.dart';
import 'package:flutter/foundation.dart';

abstract class AvesAvailability {
  Future<void> onNewIntent();

  bool get isLocked;
}

class LiveAvesAvailability implements AvesAvailability {
  bool? _isLocked;

  @override
  Future<void> onNewIntent() async {
    _isLocked = await deviceService.isLocked();
    debugPrint('Device is locked=$_isLocked');
  }

  @override
  bool get isLocked => _isLocked ?? false;
}
