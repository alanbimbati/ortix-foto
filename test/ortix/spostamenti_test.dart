import 'dart:async';

import 'package:aves/l10n/l10n.dart';
import 'package:aves/model/settings/settings.dart';
import 'package:aves/ortix/spostamenti.dart';
import 'package:aves/services/common/services.dart';
import 'package:aves/services/storage_permission_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../common.dart';

const _sync = MethodChannel('it.ortix.foto/sync');
const _permission = MethodChannel('deckers.thibault/aves/storage_permission');

void main() {
  setUpAll(() async {
    await setUpAllServices();
    getIt.registerLazySingleton<StoragePermissionService>(PlatformStoragePermissionService.new);
  });
  setUp(() async => await setUpServices());
  tearDownAll(() async => await tearDownAllServices());

  Map? warning;
  Map? asked;

  Future<BuildContext> open(WidgetTester tester) async {
    asked = null;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_sync, (call) async {
      if (call.method != 'conseguenze') return null;
      asked = call.arguments as Map;
      return warning;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_sync, null));
    late BuildContext context;
    await tester.pumpWidget(
      ChangeNotifierProvider<Settings>.value(
        value: settings,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: Builder(
            builder: (v) {
              context = v;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    return context;
  }

  /// Sposta e tocca [answer], se la finestra compare. Restituisce (finestra comparsa, esito).
  Future<(bool, bool?)> move(WidgetTester tester, BuildContext context, {String answer = 'MOVE'}) async {
    bool? result;
    unawaited(confermaSpostamento(context: context, message: 'Move?', paths: ['/DCIM/a.jpg'], destination: '/Pictures/x').then((v) => result = v));
    await tester.pumpAndSettle();
    final shown = find.text('Move?').evaluate().isNotEmpty;
    if (shown) {
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
    }
    return (shown, result);
  }

  testWidgets('la conferma compare una volta sola, un annullamento non conta', (tester) async {
    warning = null;
    final context = await open(tester);
    expect(await move(tester, context, answer: 'CANCEL'), (true, false));
    expect(settings.moveExplained, false);
    expect(await move(tester, context), (true, true));
    expect(asked!['destination'], '/Pictures/x');
    expect(await move(tester, context), (false, true));
    expect(await move(tester, context), (false, true));
  });

  testWidgets('la prima uscita da una cartella sincronizzata si spiega comunque, una volta', (tester) async {
    warning = null;
    final context = await open(tester);
    expect(await move(tester, context), (true, true));
    // una nota che non riguarda gli altri dispositivi non riapre la finestra
    warning = {'text': 'non condivisa', 'disappears': false};
    expect(await move(tester, context), (false, true));
    warning = {'text': 'sparirà anche da: Pc', 'disappears': true};
    expect(await move(tester, context, answer: 'CANCEL'), (true, false));
    expect(await move(tester, context), (true, true));
    asked = null;
    expect(await move(tester, context), (false, true));
    expect(asked, isNull);
  });

  testWidgets('la scelta sopravvive al riavvio e si riattiva dalle impostazioni', (tester) async {
    warning = {'text': 'sparirà anche da: Pc', 'disappears': true};
    final context = await open(tester);
    expect(await move(tester, context), (true, true));

    await tester.runAsync(() => settings.init(monitorPlatformSettings: false, shouldSanitize: false));
    expect(await move(tester, context), (false, true));

    impostaConfermaSpostamenti(true);
    expect(await move(tester, context), (true, true));
    expect(await move(tester, context), (true, true));

    impostaConfermaSpostamenti(false);
    expect(await move(tester, context), (true, true));
    expect(await move(tester, context), (false, true));
  });

  testWidgets('la gestione dei contenuti si propone una volta, e solo se serve', (tester) async {
    final context = await open(tester);
    bool? granted;
    var opened = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_permission, (call) async {
      if (call.method == 'getMediaManagement') return granted;
      opened++;
      return false;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_permission, null));

    // Android 11, o permesso già dato: niente finestra
    for (final v in [null, true]) {
      granted = v;
      await proponiGestioneContenuti(context);
      expect(settings.mediaManagementOffered, false);
    }

    granted = false;
    var done = false;
    unawaited(proponiGestioneContenuti(context).then((_) => done = true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('NO, THANKS'));
    await tester.pumpAndSettle();
    expect((done, opened, settings.mediaManagementOffered), (true, 0, true));

    await proponiGestioneContenuti(context);
    await tester.pumpAndSettle();
    expect(find.text('NO, THANKS'), findsNothing);
  });
}
