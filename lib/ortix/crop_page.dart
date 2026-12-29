import 'dart:math';

import 'package:aves/model/entry/entry.dart';
import 'package:aves/model/entry/extensions/images.dart';
import 'package:aves/ortix/crop.dart';
import 'package:aves/ortix/testi.dart';
import 'package:aves/widgets/common/extensions/build_context.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Ritaglio. Restituisce l'indirizzo della copia salvata; l'originale non cambia.
class const CropPage({
  super.key,
  required final AvesEntry entry,
}) extends StatefulWidget {
  static const routeName = '/viewer/crop';

  @override
  State<CropPage> createState() => _CropPageState();
}

enum _Shape { free, original, square, fourThree, sixteenNine }

class _CropPageState extends State<CropPage> {
  Rect _area = CropArea.full;
  _Shape _shape = .free;
  bool _saving = false;
  String? _error;

  Size get _size => widget.entry.displaySize;

  bool get _portrait => _size.height > _size.width;

  double? get _pixelRatio => switch (_shape) {
    .free => null,
    .original => _size.aspectRatio,
    .square => 1,
    .fourThree => _portrait ? 3 / 4 : 4 / 3,
    .sixteenNine => _portrait ? 9 / 16 : 16 / 9,
  };

  // in frazioni dell'immagine
  double? get _ratio {
    final ratio = _pixelRatio;
    return ratio == null ? null : ratio / _size.aspectRatio;
  }

  String _shapeName(_Shape shape) => switch (shape) {
    .free => t(context, 'Libero', 'Free'),
    .original => t(context, 'Originale', 'Original'),
    .square => '1:1',
    .fourThree => _portrait ? '3:4' : '4:3',
    .sixteenNine => _portrait ? '9:16' : '16:9',
  };

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final uri = await CropService.crop(widget.entry, _area);
      if (mounted) Navigator.of(context).pop(uri);
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = t(context, 'Non sono riuscito a salvare il ritaglio. L\'originale non è cambiato.', 'I could not save the crop. The original has not changed.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // l'anteprima è chiesta in punti: la densità dello schermo la moltiplica
    final longest = min(1600.0, max(_size.width, _size.height)) / MediaQuery.devicePixelRatioOf(context);
    return PopScope(
      canPop: !_saving,
      child: Theme(
        data: ThemeData.dark(),
        child: Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            title: Text(t(context, 'Ritaglia', 'Crop')),
            actions: [
              TextButton(
                onPressed: _saving || _area == CropArea.full ? null : _save,
                child: Text(t(context, 'Salva copia', 'Save copy')),
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                if (_saving) const LinearProgressIndicator(),
                Expanded(
                  child: Padding(
                    // lontano dai bordi, dove valgono i gesti di sistema
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: AspectRatio(
                        aspectRatio: _size.aspectRatio,
                        child: LayoutBuilder(
                          builder: (context, constraints) => _buildEditor(constraints.biggest, longest),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(
                    _error ?? t(context, 'Salva una copia accanto all\'originale, che non cambia.', 'Saves a copy next to the original, which does not change.'),
                    textAlign: .center,
                    style: TextStyle(color: _error != null ? const Color(0xFFF28B82) : Colors.white70),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    spacing: 8,
                    children: _Shape.values
                        .map(
                          (v) => ChoiceChip(
                            label: Text(_shapeName(v)),
                            selected: _shape == v,
                            onSelected: _saving
                                ? null
                                : (_) => setState(() {
                                    _shape = v;
                                    final ratio = _ratio;
                                    if (ratio != null) _area = CropArea.centered(ratio);
                                  }),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEditor(Size box, double extent) {
    final rect = Rect.fromLTRB(_area.left * box.width, _area.top * box.height, _area.right * box.width, _area.bottom * box.height);
    Offset fraction(Offset delta) => Offset(delta.dx / box.width, delta.dy / box.height);

    Widget corner(bool left, bool top) {
      const double touch = 48;
      return Positioned(
        left: (left ? rect.left : rect.right) - touch / 2,
        top: (top ? rect.top : rect.bottom) - touch / 2,
        width: touch,
        height: touch,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: _saving
              ? null
              : (details) => setState(
                  () => _area = CropArea.dragCorner(_area, left: left, top: top, delta: fraction(details.delta), ratio: _ratio),
                ),
          child: const Center(
            child: DecoratedBox(
              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: SizedBox(width: 18, height: 18),
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: context.l10n.entryActionCrop,
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          Image(
            image: widget.entry.getThumbnail(extent: extent),
            fit: BoxFit.fill,
            gaplessPlayback: true,
          ),
          CustomPaint(painter: _CropPainter(rect)),
          Positioned.fromRect(
            rect: rect,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onPanUpdate: _saving ? null : (details) => setState(() => _area = CropArea.move(_area, fraction(details.delta))),
            ),
          ),
          corner(true, true),
          corner(false, true),
          corner(true, false),
          corner(false, false),
        ],
      ),
    );
  }
}

class _CropPainter extends CustomPainter {
  final Rect rect;

  new(this.rect);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), Path()..addRect(rect)),
      Paint()..color = const Color(0xA0000000),
    );
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x80FFFFFF);
    for (var i = 1; i < 3; i++) {
      final x = rect.left + rect.width * i / 3, y = rect.top + rect.height * i / 3;
      canvas
        ..drawLine(Offset(x, rect.top), Offset(x, rect.bottom), line)
        ..drawLine(Offset(rect.left, y), Offset(rect.right, y), line);
    }
    canvas.drawRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _CropPainter oldDelegate) => oldDelegate.rect != rect;
}
