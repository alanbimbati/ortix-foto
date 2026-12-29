import 'package:material_ui/material_ui.dart';

/// Lo stesso segno dell'icona.
class const OrtixLogo({
  super.key,
  required final double size,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/logo.png',
    width: size,
    height: size,
    filterQuality: .medium,
  );
}
