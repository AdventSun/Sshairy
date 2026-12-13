part of 'transfers.dart';

/// A single unattended batch. Only the caller's opaque token and relative names leave the client.
/// The queue receives exact per-target decisions, never a blanket overwrite switch.
class TransferReview {
  TransferReview._();
  final _choices = <String, ({FileEntry incoming, FileEntry existing, bool replace})>{};
  Map<String, Object?>? _warning;
  Map<String, Object?>? get warning => _warning;

  ConflictChoice? _choice(Conflict conflict) {
    if (conflict.kind == ConflictKind.directory) return ConflictChoice.merge;
    final item = _choices[conflict.path];
    if (item == null) return null;
    if (!item.replace) return ConflictChoice.skip;
    if (conflict.kind != ConflictKind.file ||
        !item.incoming.sameAs(conflict.incoming) ||
        item.incoming.mode != conflict.incoming.mode ||
        !item.existing.sameAs(conflict.existing) ||
        item.existing.mode != conflict.existing.mode) {
      return null;
    }
    return ConflictChoice.replace;
  }

  static Future<TransferReview> inspect({
    required FileSystems pool,
    required String scope,
    required HostId? from,
    required HostId? to,
    required List<String> paths,
    required String targetDir,
    required List<String> exclude,
    required bool Function() isCurrent,
    required bool Function(String path) canOverwrite,
    String? fromGrant,
    String? toGrant,
    CancellationToken? cancel,
    DateTime? deadline,
    String? conflictToken,
    bool? overwrite,
    Set<int>? overwriteIds,
  }) async {
    if (overwrite != null && overwriteIds != null) throw const OpFailure('invalidArgument');
    final review = TransferReview._();
    FsHandle? source, target;
    Future<FsHandle> acquire(HostId? host) =>
        pool.acquire(host, const NoPrompts(), cancel: cancel, deadline: deadline, isAuthorized: isCurrent);
    void check() {
      if (cancel?.isCancelled == true) throw const OpFailure('cancelled');
      if (!isCurrent() || source?.isCurrent == false || target?.isCurrent == false) {
        throw const OpFailure('scopeChanged');
      }
    }

    try {
      source = await acquire(from);
      check();
      target = await acquire(to);
      check();
      final src = source.fs, dst = target.fs;
      final conflicts = <({String path, String relative, FileEntry incoming, FileEntry existing})>[];
      var seen = 0;

      // Descend only into overlapping directories. New subtrees cannot contain conflicts.
      Future<void> visit(
        String path,
        String dest,
        String relative,
        FileEntry incoming,
        int depth, {
        Map<String, FileEntry>? siblings,
      }) async {
        check();
        final existing = siblings == null ? await dst.stat(dest) : siblings[incoming.name];
        check();
        if (existing == null) return;
        if (!incoming.isDir || !existing.isDir) {
          conflicts.add((path: dest, relative: relative, incoming: incoming, existing: existing));
          return;
        }
        if (depth > maxScanDepth) throw const OpFailure('tooDeep');
        final List<FileEntry> entries;
        if (src is BoundedFileListing) {
          final listing = await (src as BoundedFileListing).listBounded(
            path,
            maxScanned: maxScanEntries - seen,
            cancel: cancel,
          );
          if (!listing.complete) throw const OpFailure('tooMany');
          entries = listing.entries;
        } else {
          entries = await src.list(path);
        }
        check();
        seen += entries.length;
        if (seen > maxScanEntries) throw const OpFailure('tooMany');
        // One SFTP listing per shared directory avoids a round trip for every file.
        // Local targets use native stat so case-insensitive matching follows the actual filesystem.
        Map<String, FileEntry>? children;
        if (to != null && entries.length > 1 && dst is BoundedFileListing) {
          final names = entries.map((entry) => entry.name).toSet();
          final listing = await (dst as BoundedFileListing).listBounded(
            dest,
            maxScanned: maxScanEntries,
            accept: names.contains,
            cancel: cancel,
          );
          check();
          if (listing.complete) children = {for (final entry in listing.entries) entry.name: entry};
        }
        entries.sort((a, b) => a.name.compareTo(b.name));
        for (final entry in entries) {
          if (nameMatchesAny(entry.name, exclude) || entry.kind == FileKind.link || entry.kind == FileKind.other) {
            continue;
          }
          if (!validCopyName(entry.name, src.style) || !validCopyName(entry.name, dst.style)) {
            throw const OpFailure('invalidName');
          }
          await visit(
            src.style.join(path, entry.name),
            dst.style.join(dest, entry.name),
            '$relative/${entry.name}',
            entry,
            depth + 1,
            siblings: children,
          );
        }
      }

      final names = <String>{};
      for (final path in paths) {
        final name = src.style.name(path);
        if (!validCopyName(name, dst.style) || !names.add(dst.style == PathStyle.windows ? name.toLowerCase() : name)) {
          throw const OpFailure('invalidName');
        }
        check();
        final incoming = await src.stat(path);
        if (incoming == null) throw const OpFailure('sourceMissing');
        if (incoming.kind != FileKind.file && !incoming.isDir) throw const OpFailure('unsupportedType');
        await visit(path, dst.style.join(targetDir, name), name, incoming, 0);
      }
      check();
      if (conflicts.isEmpty) return review;

      Map<String, Object?> version(FileEntry entry) => {
        'kind': entry.kind.name,
        'size': ?entry.size,
        'modified': ?entry.modified?.toUtc().toIso8601String(),
        'mode': ?entry.mode,
      };
      final rows = <Map<String, Object?>>[];
      final versions = <Object?>[];
      var bytes = 0;
      for (final (index, item) in conflicts.indexed) {
        final incoming = version(item.incoming), existing = version(item.existing);
        final replaceable =
            dst.canReplace &&
            item.incoming.kind == FileKind.file &&
            item.existing.kind == FileKind.file &&
            canOverwrite(item.path);
        versions.add([item.relative, incoming, existing, replaceable]);
        final id = index + 1;
        review._choices[item.path] = (
          incoming: item.incoming,
          existing: item.existing,
          replace: replaceable && (overwrite == true || overwriteIds?.contains(id) == true),
        );
        if (rows.length == index && index < 200) {
          final row = {
            'id': id,
            'path': redactSecrets(item.relative).text,
            'source': incoming,
            'target': existing,
            'canOverwrite': replaceable,
          };
          bytes += utf8.encode(jsonEncode(row)).length + 1;
          if (bytes <= 96 * 1024) rows.add(row);
        }
      }
      final token = transferConflictToken(
        utf8.encode(scope),
        utf8.encode(jsonEncode([from?.value, fromGrant, paths, to?.value, toGrant, targetDir, exclude, versions])),
      );
      if (conflictToken != token || (overwrite == null && overwriteIds == null)) {
        review._warning = {
          'warning': 'conflict',
          'transferIds': const <String>[],
          'conflictToken': token,
          'conflictCount': conflicts.length,
          'conflicts': rows,
          'truncated': rows.length < conflicts.length,
          'next': 'Nothing queued. Repeat the same batch with conflictToken and either overwrite (true for all replaceable files, false to skip conflicts) or overwriteIds (only listed IDs).',
        };
      } else if (overwriteIds != null &&
          overwriteIds.any((id) => id < 1 || id > rows.length || rows[id - 1]['canOverwrite'] != true)) {
        throw const OpFailure('invalidArgument');
      }
      return review;
    } finally {
      target?.release();
      source?.release();
    }
  }
}
