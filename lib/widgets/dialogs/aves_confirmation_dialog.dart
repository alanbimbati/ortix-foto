import 'package:material_ui/material_ui.dart';

import 'aves_dialog.dart';

Future<bool> showConfirmationDialog({
  required BuildContext context,
  required String message,
  String? ok,
  String? cancel,
}) async {
  final confirmed = await showAvesDialog<bool>(
    context: context,
    builder: (context) => AvesMessageDialog(
      message: message,
      actions: [
        CancelButton<bool>(text: cancel, result: false),
        OkButton<bool>(text: ok?.toUpperCase(), result: true),
      ],
    ),
    routeSettings: const RouteSettings(name: AvesDialog.confirmationRouteName),
  );
  return confirmed ?? false;
}
