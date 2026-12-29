import 'dart:math';

import 'package:aves/model/entry/entry.dart';
import 'package:flutter/services.dart';

/// Zona di ritaglio in frazioni (0-1) dell'immagine come si vede.
class CropArea {
  /// Lato minimo, in frazione.
  static const double minSide = .05;
  static const Rect full = Rect.fromLTRB(0, 0, 1, 1);

  static Rect move(Rect area, Offset delta) {
    final left = (area.left + delta.dx).clamp(0.0, 1 - area.width);
    final top = (area.top + delta.dy).clamp(0.0, 1 - area.height);
    return Rect.fromLTWH(left, top, area.width, area.height);
  }

  /// Sposta un angolo. [ratio] è larghezza/altezza in frazioni, null se la forma è libera.
  static Rect dragCorner(Rect area, {required bool left, required bool top, required Offset delta, double? ratio}) {
    final anchor = Offset(left ? area.right : area.left, top ? area.bottom : area.top);
    final maxWidth = left ? anchor.dx : 1 - anchor.dx;
    final maxHeight = top ? anchor.dy : 1 - anchor.dy;
    var width = (area.width + (left ? -delta.dx : delta.dx)).clamp(min(minSide, maxWidth), maxWidth);
    var height = (area.height + (top ? -delta.dy : delta.dy)).clamp(min(minSide, maxHeight), maxHeight);
    if (ratio != null) {
      width = max(width, height * ratio);
      width = min(width, min(maxWidth, maxHeight * ratio));
      height = width / ratio;
    }
    return Rect.fromLTRB(
      left ? anchor.dx - width : anchor.dx,
      top ? anchor.dy - height : anchor.dy,
      left ? anchor.dx : anchor.dx + width,
      top ? anchor.dy : anchor.dy + height,
    );
  }

  /// La zona più grande con questa forma, al centro.
  static Rect centered(double ratio) {
    final width = min(1.0, ratio);
    final height = width / ratio;
    return Rect.fromCenter(center: const Offset(.5, .5), width: width, height: height);
  }
}

class CropService {
  static const _platform = MethodChannel('it.ortix.foto/ritaglio');

  /// Salva il ritaglio in un file nuovo accanto all'originale e ne restituisce l'indirizzo.
  static Future<String?> crop(AvesEntry entry, Rect area) async {
    final result = await _platform.invokeMethod('ritaglia', {
      'entry': entry.toPlatformEntryMap(),
      'left': area.left,
      'top': area.top,
      'right': area.right,
      'bottom': area.bottom,
    });
    return (result as Map?)?['uri'] as String?;
  }
}
