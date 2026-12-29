import 'dart:async';
import 'dart:io';

import 'package:aves/model/entry/entry.dart';
import 'package:aves/model/metadata/trash.dart';
import 'package:aves/model/source/collection_source.dart';
import 'package:aves/services/common/services.dart';
import 'package:aves/utils/android_file_utils.dart';
import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

mixin TrashMixin on SourceBase {
  Future<void> loadTrashDetails() async {
    final saved = await localMediaDb.loadAllTrashDetails();
    saved.forEach((details) => getEntryById(details.id)?.trashDetails = details);
  }

  Future<Set<AvesEntry>> recoverUntrackedTrashItems() async {
    final newEntries = <AvesEntry>{};

    final knownPaths = allEntries.map((v) => v.trashDetails?.path).nonNulls.toSet();
    final untrackedPaths = await storageService.getUntrackedTrashPaths(knownPaths);
    if (untrackedPaths.isNotEmpty) {
      debugPrint('Recovering ${untrackedPaths.length} untracked bin items');
      final recoveryPath = pContext.join(androidFileUtils.picturesPath, AndroidFileUtils.recoveryDir);
      await Future.forEach(untrackedPaths, (untrackedPath) async {
        debugPrint('Recovering bin item at path=$untrackedPath');
        final isDirectory = await FileSystemEntity.isDirectory(untrackedPath);
        if (isDirectory) {
          await reportService.recordError('Untracked bin item at path=$untrackedPath is a directory. Left untouched.');
        } else {
          TrashDetails _buildTrashDetails(int id) => TrashDetails(
            id: id,
            path: untrackedPath,
            dateMillis: DateTime.now().millisecondsSinceEpoch,
          );

          final uri = Uri.file(untrackedPath).toString();
          final entry = allEntries.firstWhereOrNull((v) => v.uri == uri);
          if (entry != null) {
            // there is already a matching entry
            // but missing trash details, and possibly not marked as trash
            debugPrint('Recovering bin item at uri=$uri yielded known entry=$entry');
            final id = entry.id;
            entry.contentId = null;
            entry.trashed = true;
            entry.trashDetails = _buildTrashDetails(id);
            // persist
            await localMediaDb.updateEntry(id, entry);
            await localMediaDb.updateTrash(id, entry.trashDetails);
          } else {
            // there is no matching entry
            final sourceEntry = await mediaFetchService.getEntry(uri, null, allowUnsized: true);
            debugPrint('Recovering bin item at uri=$uri yielded new entry=$sourceEntry');
            if (sourceEntry != null) {
              final id = localMediaDb.nextId;
              sourceEntry.id = id;
              sourceEntry.path = pContext.join(recoveryPath, pContext.basename(untrackedPath));
              sourceEntry.trashed = true;
              sourceEntry.trashDetails = _buildTrashDetails(id);
              newEntries.add(sourceEntry);
            } else {
              await reportService.recordError('Untracked bin item at uri=$uri is not a valid media file. Left untouched.');
            }
          }
        }
      });
    }
    return newEntries;
  }
}
