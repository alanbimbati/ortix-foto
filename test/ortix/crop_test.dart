import 'dart:ui';

import 'package:aves/ortix/crop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('spostare non esce dai bordi e non cambia misura', () {
    const area = Rect.fromLTRB(.2, .2, .6, .7);
    for (final delta in const [Offset(-1, -1), Offset(1, 1), Offset(.1, -.1)]) {
      final moved = CropArea.move(area, delta);
      expect(moved.width, closeTo(area.width, 1e-9));
      expect(moved.height, closeTo(area.height, 1e-9));
      expect(moved.left >= 0 && moved.top >= 0 && moved.right <= 1 + 1e-9 && moved.bottom <= 1 + 1e-9, true);
    }
  });

  test('gli angoli restano dentro, non si incrociano e tengono la forma', () {
    const area = Rect.fromLTRB(.3, .3, .6, .6);
    for (final left in [true, false]) {
      for (final top in [true, false]) {
        for (final ratio in [null, 1.0, .5, 2.0]) {
          for (final delta in const [Offset(-2, -2), Offset(2, 2), Offset(.05, -.02), Offset(-2, 2)]) {
            final r = CropArea.dragCorner(area, left: left, top: top, delta: delta, ratio: ratio);
            expect(r.width > 0 && r.height > 0, true);
            expect(r.left >= -1e-9 && r.top >= -1e-9 && r.right <= 1 + 1e-9 && r.bottom <= 1 + 1e-9, true, reason: '$left $top $ratio $delta $r');
            if (ratio != null) expect(r.width / r.height, closeTo(ratio, 1e-6));
            // l'angolo opposto sta fermo
            expect(left ? r.right : r.left, closeTo(left ? area.right : area.left, 1e-9));
            expect(top ? r.bottom : r.top, closeTo(top ? area.bottom : area.top, 1e-9));
          }
        }
      }
    }
  });

  test('la forma scelta parte più grande possibile e al centro', () {
    for (final ratio in [.4, 1.0, 1.8]) {
      final r = CropArea.centered(ratio);
      expect(r.width / r.height, closeTo(ratio, 1e-9));
      expect(r.center, const Offset(.5, .5));
      expect(r.width > 1 - 1e-9 || r.height > 1 - 1e-9, true);
    }
  });
}
