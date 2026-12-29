import 'package:flutter/widgets.dart';

/// Testi propri di Ortix Foto: italiano o, per tutte le altre lingue, inglese.
bool parlaItaliano(BuildContext context) => Localizations.localeOf(context).languageCode == 'it';

String t(BuildContext context, String it, String en) => parlaItaliano(context) ? it : en;
