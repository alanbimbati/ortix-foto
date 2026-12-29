import 'package:aves/services/common/services.dart';

final Device device = Device._private();

class Device._private() {
  late final String _packageName, _packageVersion, _userAgent;
  late final int? _availableProcessors;
  late final bool _canPinShortcut, _showPinShortcutFeedback;
  late final bool _isDynamicColorAvailable, _supportEdgeToEdgeUIMode, _supportPictureInPicture;
  late final bool _isPhysicalDevice, _isTelevision;

  String get packageName => _packageName;

  String get packageVersion => _packageVersion;

  String get userAgent => _userAgent;

  int? get availableProcessors => _availableProcessors;

  bool get canPinShortcut => _canPinShortcut;

  bool get isDynamicColorAvailable => _isDynamicColorAvailable;

  bool get isPhysicalDevice => _isPhysicalDevice;

  bool get isTelevision => _isTelevision;

  bool get showPinShortcutFeedback => _showPinShortcutFeedback;

  bool get supportEdgeToEdgeUIMode => _supportEdgeToEdgeUIMode;

  bool get supportPictureInPicture => _supportPictureInPicture;

  Future<void> init() async {
    final packageInfo = await deviceService.getPackageInfo();
    _packageName = packageInfo.packageName;
    _packageVersion = packageInfo.version;
    _userAgent = '$_packageName/$_packageVersion';

    final androidInfo = await deviceService.getAndroidInfo();
    _isPhysicalDevice = androidInfo.isPhysicalDevice;
    _isTelevision = androidInfo.systemFeatures.contains('android.software.leanback');

    _availableProcessors = await deviceService.getAvailableProcessors();

    final capabilities = await deviceService.getCapabilities();
    _canPinShortcut = capabilities['canPinShortcut'] as bool? ?? false;
    _isDynamicColorAvailable = capabilities['isDynamicColorAvailable'] as bool? ?? false;
    _showPinShortcutFeedback = capabilities['showPinShortcutFeedback'] as bool? ?? false;
    _supportEdgeToEdgeUIMode = capabilities['supportEdgeToEdgeUIMode'] as bool? ?? false;
    _supportPictureInPicture = capabilities['supportPictureInPicture'] as bool? ?? false;
  }
}
