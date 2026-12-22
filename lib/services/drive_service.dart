import 'dart:async';
import 'dart:convert';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;

/// Google Drive backup using the `drive.file` scope (the app can only see
/// files it created). The backup is a single JSON file in a "CaloSnap" folder.
class DriveService {
  DriveService._();
  static final DriveService instance = DriveService._();

  static const List<String> scopes = [drive.DriveApi.driveFileScope];
  static const String folderName = 'CaloSnap';
  static const String fileName = 'calosnap_backup.json';

  bool _initialized = false;

  Future<void> _init() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize();
    _initialized = true;
  }

  /// Gets an authorized Drive client. If [interactive] is true, shows the
  /// Google consent UI when needed.
  Future<drive.DriveApi> _api({bool interactive = true}) async {
    await _init();
    final client = GoogleSignIn.instance.authorizationClient;
    GoogleSignInClientAuthorization? authz =
        await client.authorizationForScopes(scopes);
    if (authz == null) {
      if (!interactive) throw StateError('Not authorized');
      authz = await client.authorizeScopes(scopes);
    }
    return drive.DriveApi(authz.authClient(scopes: scopes));
  }

  /// Connects and returns the account e-mail (if available).
  Future<String> connect() async {
    final api = await _api();
    final about = await api.about.get($fields: 'user(emailAddress)');
    return about.user?.emailAddress ?? 'Google Drive';
  }

  Future<void> disconnect() async {
    await _init();
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (_) {
      await GoogleSignIn.instance.signOut();
    }
  }

  Future<String> _folderId(drive.DriveApi api) async {
    final res = await api.files.list(
      q: "mimeType='application/vnd.google-apps.folder' and name='$folderName' and trashed=false",
      spaces: 'drive',
      $fields: 'files(id)',
    );
    if (res.files != null && res.files!.isNotEmpty) return res.files!.first.id!;
    final folder = await api.files.create(
      drive.File()
        ..name = folderName
        ..mimeType = 'application/vnd.google-apps.folder',
      $fields: 'id',
    );
    return folder.id!;
  }

  Future<String?> _fileId(drive.DriveApi api, String folderId) async {
    final res = await api.files.list(
      q: "name='$fileName' and '$folderId' in parents and trashed=false",
      spaces: 'drive',
      orderBy: 'modifiedTime desc',
      $fields: 'files(id)',
    );
    return (res.files == null || res.files!.isEmpty) ? null : res.files!.first.id;
  }

  Future<void> upload(String json) async {
    final api = await _api();
    final folderId = await _folderId(api);
    final existing = await _fileId(api, folderId);
    final bytes = utf8.encode(json);
    final media = drive.Media(Stream.value(bytes), bytes.length,
        contentType: 'application/json');
    if (existing == null) {
      await api.files.create(
        drive.File()
          ..name = fileName
          ..parents = [folderId]
          ..mimeType = 'application/json',
        uploadMedia: media,
      );
    } else {
      await api.files.update(drive.File(), existing, uploadMedia: media);
    }
  }

  /// Returns backup JSON or null if none exists.
  Future<String?> download() async {
    final api = await _api();
    final folderId = await _folderId(api);
    final id = await _fileId(api, folderId);
    if (id == null) return null;
    final media = await api.files.get(id,
        downloadOptions: drive.DownloadOptions.fullMedia) as drive.Media;
    final chunks = <int>[];
    await for (final c in media.stream) {
      chunks.addAll(c);
    }
    return utf8.decode(chunks);
  }
}
