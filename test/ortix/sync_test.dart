import 'package:aves/l10n/l10n.dart';
import 'package:aves/model/settings/settings.dart';
import 'package:aves/ortix/conferme.dart';
import 'package:aves/ortix/sync.dart';
import 'package:aves/ortix/sync_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../common.dart';

void main() {
  setUpAll(() async => await setUpAllServices());
  setUp(() async => await setUpServices());
  tearDownAll(() async => await tearDownAllServices());

  Map info(String state, String icon, String tint, {bool show = true}) => {
    'state': state, 'icon': icon, 'tint': tint, 'text': state, 'show': show,
    'devices': [
      {'name': 'Pc', 'text': 'x', 'tint': tint, 'fill': 1.0, 'connected': true, 'lastSeen': 5},
    ],
  };

  test('lettura dello stato', () {
    final v = SyncInfo.fromMap(info('COPIED', 'COPIATO', 'VERDE'));
    expect(v.tint, SyncTint.verde);
    expect(v.devices.single.lastSeen, isNotNull);
    // un colore sconosciuto non diventa mai verde
    expect(SyncInfo.fromMap(info('COPIED', 'COPIATO', 'NUOVO')).tint, SyncTint.grigio);
  });

  test('ogni stato ha un\'icona sua', () {
    const names = ['COLLEGATA', 'FUORI', 'SPENTO', 'IGNORATO', 'IN_CORSO', 'DA_CONTROLLARE', 'COPIATO', 'ULTIMO_NOTO', 'SOLO_QUI', 'CONFLITTO', 'ERRORE', 'SCONOSCIUTO', 'ALLINEATA'];
    expect(names.map(syncIcon).toSet().length, names.length);
  });

  testWidgets('mentre la griglia corre non chiede lo stato, poi lo chiede quando si ferma', (tester) async {
    const channel = MethodChannel('it.ortix.foto/sync');
    final messenger = tester.binding.defaultBinaryMessenger;
    var asked = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'stato') return null;
      asked++;
      return {...info('COPIED', 'COPIATO', 'VERDE'), 'text': 'Su Pc'};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    final physics = _Fast();
    await tester.pumpWidget(
      MaterialApp(
        home: ListView(
          physics: physics,
          children: const [SyncBadge(path: '/corsa.jpg')],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    expect(asked, 0);

    physics.fast.value = false;
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(asked, 1);
    expect(find.bySemanticsLabel('Syncthing: Su Pc'), findsOneWidget);
  });

  testWidgets('il bollino compare da solo e segue i cambiamenti di Syncthing', (tester) async {
    const channel = MethodChannel('it.ortix.foto/sync');
    final messenger = tester.binding.defaultBinaryMessenger;
    var text = 'Su Pc e Raspberry';
    messenger.setMockMethodCallHandler(channel, (call) async => call.method == 'stato' ? {...info('COPIED', 'COPIATO', 'VERDE'), 'text': text} : null);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const MaterialApp(home: SyncBadge(path: '/a.jpg')));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump();
    expect(find.bySemanticsLabel('Syncthing: Su Pc e Raspberry'), findsOneWidget);

    text = 'Su Pc';
    await syncService.recheck();
    await tester.pump();
    await tester.pump();
    expect(find.bySemanticsLabel('Syncthing: Su Pc'), findsOneWidget);
  });

  testWidgets('la conferma aspetta Syncthing e mostra l\'avviso', (tester) async {
    const channel = MethodChannel('it.ortix.foto/sync');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'conseguenze') return null;
      await Future.delayed(const Duration(milliseconds: 500));
      return {'text': 'sparirà anche da: Pc', 'disappears': true};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    bool? confirmed;
    await tester.pumpWidget(
      ChangeNotifierProvider<Settings>.value(
        value: settings,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => confirmed = await confermaOriginali(context: context, message: 'Eliminare?', ok: 'Elimina', syncPaths: ['/a.jpg']),
              child: const Text('apri'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('apri'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    TextButton button() => tester.widget(find.widgetWithText(TextButton, 'ELIMINA'));
    expect(button().onPressed, isNull);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('sparirà anche da: Pc'), findsOneWidget);
    expect(button().onPressed, isNotNull);
    await tester.tap(find.text('ELIMINA'));
    await tester.pump(const Duration(seconds: 1));
    expect(confirmed, true);
  });
}

/// Finge una griglia che corre veloce.
class _Fast extends ScrollPhysics {
  final ValueNotifier<bool> fast = ValueNotifier(true);

  @override
  ScrollPhysics applyTo(ScrollPhysics? ancestor) => this;

  @override
  bool recommendDeferredLoading(double velocity, ScrollMetrics metrics, BuildContext context) => fast.value;
}
