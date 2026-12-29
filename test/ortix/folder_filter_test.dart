import 'package:aves/model/settings/settings.dart';
import 'package:aves/model/source/collection_source.dart';
import 'package:aves/model/source/media_store_source.dart';
import 'package:aves/ortix/folder_filter.dart';
import 'package:aves/services/common/services.dart';
import 'package:aves/services/media/media_store_service.dart';
import 'package:aves_model/aves_model.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../common.dart';
import '../fake/media_fetch_service.dart';
import '../fake/media_store_service.dart';
import '../fake/storage_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const internal = FakeStorageService.primaryPath, card = FakeStorageService.removablePath;

  setUpAll(() async => await setUpAllServices());
  setUp(() async => await setUpServices());
  tearDownAll(() async => await tearDownAllServices());

  Future<MediaStoreSource> initSource() async {
    final source = MediaStoreSource();
    await source.init(scope: CollectionSource.fullScope);
    while (!source.isReady) {
      await Future.pause(const Duration(milliseconds: 5));
    }
    return source;
  }

  test('DCIM, Pictures e Ortix/Foto su tutte le memorie, senza configurare nulla', () {
    final filter = FolderFilter.current();
    expect(filter.roots, [
      '${internal}DCIM/',
      '${internal}Pictures/',
      '${internal}Ortix/Foto/',
      '${card}DCIM/',
      '${card}Pictures/',
      '${card}Ortix/Foto/',
    ]);
    for (final v in ['DCIM/a.jpg', 'DCIM/Camera/a.jpg', 'Pictures/Viaggi/2024/a.jpg', 'pictures/a.jpg']) {
      expect(filter.accepts('$internal$v'), true, reason: v);
      expect(filter.accepts('$card$v'), true, reason: v);
    }
    for (final v in ['a.jpg', 'Download/a.jpg', 'Movies/a.mp4', 'Pictures2/a.jpg', 'Documents/DCIM/a.jpg', 'Android/media/com.whatsapp/a.jpg']) {
      expect(filter.accepts('$internal$v'), false, reason: v);
    }
    expect(filter.accepts(null), false);
    expect(filter.acceptsDirectory('${internal}DCIM'), true);
    expect(filter.acceptsDirectory('${internal}Download'), false);
  });

  test('versioni e temporanei di Syncthing', () {
    final filter = FolderFilter.current();
    for (final v in ['.stversions/a.jpg', 'x/.stversions/y/a.jpg', '.stfolder/a.jpg', '.syncthing.a.jpg.tmp', 'x/~syncthing~a.jpg.tmp']) {
      expect(filter.accepts('${internal}DCIM/$v'), false, reason: v);
    }
    expect(filter.accepts('${internal}DCIM/stversions/a.jpg'), true);
  });

  test('una cartella aggiunta vale con le sue sottocartelle', () {
    settings.extraFolders = ['${internal}Download/Foto'];
    final filter = FolderFilter.current();
    expect(filter.accepts('${internal}Download/Foto/x/a.jpg'), true);
    expect(filter.accepts('${internal}Download/a.jpg'), false);
    expect(filter.accepts('${internal}Download/Foto2/a.jpg'), false);
  });

  test('le cartelle arrivano ad Android in ogni lettura', () async {
    final calls = <String, Object?>{};
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const channel = MethodChannel('deckers.thibault/aves/media_store');
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls[call.method] = (call.arguments as Map)['roots'];
      return [];
    });
    final service = PlatformMediaStoreService();
    await service.checkObsoleteContentIds([1]);
    await service.checkObsoletePaths({1: 'x'});
    await service.getChangedUris({});
    messenger.setMockMethodCallHandler(channel, null);
    expect(calls.length, 3);
    for (final roots in calls.values) {
      expect(roots, FolderFilter.current().roots);
    }
  });

  test('un file nuovo fuori dalle cartelle non entra nell\'indice', () async {
    final inside = FakeMediaStoreService.newImage('${internal}DCIM/Camera', 'dentro');
    final outside = FakeMediaStoreService.newImage('${internal}Download', 'fuori');
    final source = await initSource();
    (mediaFetchService as FakeMediaFetchService).entries = {inside, outside};
    await source.refreshUris({inside.uri, outside.uri});
    expect(source.allEntries.map((v) => v.uri), [inside.uri]);
  });

  test('chi viene spostato fuori esce dall\'indice, chi resta dentro no', () async {
    const camera = '${internal}DCIM/Camera', download = '${internal}Download', trips = '${internal}Pictures/Viaggi';
    final a = FakeMediaStoreService.newImage(camera, 'a'), b = FakeMediaStoreService.newImage(camera, 'b');
    (mediaStoreService as FakeMediaStoreService).entries = {a, b};
    final source = await initSource();
    for (final (entry, destination) in [(a, download), (b, trips)]) {
      await source.updateAfterMove(
        todoEntries: {entry},
        moveType: MoveType.move,
        destinationAlbums: {destination},
        movedOps: {FakeMediaStoreService.moveOpEventForMove(entry, camera, destination)},
      );
    }
    expect(source.allEntries.map((v) => v.path), ['$trips/b.jpg']);
  });
}
