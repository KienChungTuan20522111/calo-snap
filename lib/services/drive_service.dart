import 'dart:async';
import 'dart:convert';

import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;

enum DriveErrorKind {
  canceled,
  unregisteredOAuth,
  apiDisabled,
  accessDenied,
  network,
  other,
}

class DriveAuthException implements Exception {
  final DriveErrorKind kind;
  final String raw;

  DriveAuthException(this.kind, this.raw);

  @override
  String toString() => raw;
}

class SigningInfo {
  final String packageName;
  final String sha1;
  const SigningInfo({required this.packageName, required this.sha1});
}

/// Google Drive backup using the `drive.file` scope (non-sensitive; the app
/// only accesses files it created inside the "CaloSnap" folder).
class DriveService {
  DriveService._();
  static final DriveService instance = DriveService._();

  static const _infoChannel = MethodChannel('com.calosnap/app_info');
  static const List<String> scopes = [drive.DriveApi.driveFileScope];
  static const String folderName = 'CaloSnap';
  static const String fileName = 'calosnap_backup.json';

  /// Fallback fingerprint of the bundled release keystore.
  static const String defaultReleaseSha1 =
      '35:9E:70:B6:D4:45:2E:66:D8:DF:9E:5C:AD:87:2B:0B:F9:ED:54:4E';

  bool _initialized = false;

  Future<SigningInfo> getSigningInfo() async {
    try {
      final map = await _infoChannel.invokeMapMethod<String, dynamic>('getSigningInfo');
      final pkg = map?['packageName']?.toString() ?? 'com.calosnap.calo_snap';
      final sha = map?['sha1']?.toString() ?? '';
      return SigningInfo(
        packageName: pkg,
        sha1: sha.isNotEmpty ? sha : defaultReleaseSha1,
      );
    } catch (_) {
      return const SigningInfo(
        packageName: 'com.calosnap.calo_snap',
        sha1: defaultReleaseSha1,
      );
    }
  }

  Future<void> _init() async {
    if (_initialized) return;
    await GoogleSignIn.instance.initialize();
    _initialized = true;
  }

  DriveAuthException _classify(Object e) {
    if (e is DriveAuthException) return e;
    final msg = e.toString();
    if (e is GoogleSignInException) {
      if (e.code == GoogleSignInExceptionCode.canceled ||
          e.code == GoogleSignInExceptionCode.interrupted) {
        return DriveAuthException(DriveErrorKind.canceled, msg);
      }
      if (e.code == GoogleSignInExceptionCode.clientConfigurationError ||
          msg.contains('UNREGISTERED_ON_API_CONSOLE') ||
          msg.contains('DEVELOPER_ERROR') ||
          msg.contains('10:')) {
        return DriveAuthException(DriveErrorKind.unregisteredOAuth, msg);
      }
    }
    if (msg.contains('UNREGISTERED_ON_API_CONSOLE') ||
        msg.contains('DEVELOPER_ERROR')) {
      return DriveAuthException(DriveErrorKind.unregisteredOAuth, msg);
    }
    if (msg.contains('accessNotConfigured') ||
        msg.contains('SERVICE_DISABLED') ||
        msg.contains('has not been used in project') ||
        msg.contains('it is disabled')) {
      return DriveAuthException(DriveErrorKind.apiDisabled, msg);
    }
    if (msg.contains('access_denied') ||
        msg.contains('org_internal') ||
        msg.contains('status: 403')) {
      return DriveAuthException(DriveErrorKind.accessDenied, msg);
    }
    if (msg.contains('SocketException') ||
        msg.contains('network_error') ||
        msg.contains('7:')) {
      return DriveAuthException(DriveErrorKind.network, msg);
    }
    return DriveAuthException(DriveErrorKind.other, msg);
  }

  /// Gets an authorized Drive client. When [forceInteractive] is true, prompts
  /// the user via Google Play Services AuthorizationClient.
  Future<drive.DriveApi> _api({bool forceInteractive = false}) async {
    await _init();
    final client = GoogleSignIn.instance.authorizationClient;
    GoogleSignInClientAuthorization? authz;
    if (!forceInteractive) {
      authz = await client.authorizationForScopes(scopes);
    }
    authz ??= await client.authorizeScopes(scopes);
    return drive.DriveApi(authz.authClient(scopes: scopes));
  }

  /// Runs a Drive operation with automatic re-authorization on HTTP 401.
  Future<T> _withDrive<T>(
    Future<T> Function(drive.DriveApi api) fn, {
    bool forceInteractive = false,
  }) async {
    try {
      final api = await _api(forceInteractive: forceInteractive);
      return await fn(api);
    } on drive.DetailedApiRequestError catch (e) {
      if (e.status == 401) {
        try {
          final freshApi = await _api(forceInteractive: true);
          return await fn(freshApi);
        } catch (retryErr) {
          throw _classify(retryErr);
        }
      }
      throw _classify(e);
    } catch (e) {
      throw _classify(e);
    }
  }

  /// Connects, verifies Drive API is enabled, and returns the user's email.
  Future<String> connect() => _withDrive(
        (api) async {
          // Verify Drive API is enabled on the Cloud project.
          await api.files.list(
            pageSize: 1,
            spaces: 'drive',
            $fields: 'files(id)',
          );
          try {
            final about = await api.about.get($fields: 'user(emailAddress,displayName)');
            return about.user?.emailAddress ??
                about.user?.displayName ??
                'Google Drive';
          } catch (_) {
            return 'Google Drive';
          }
        },
        forceInteractive: true,
      );

  Future<void> disconnect() async {
    await _init();
    try {
      await GoogleSignIn.instance.disconnect();
    } catch (_) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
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

  Future<void> upload(String json) => _withDrive((api) async {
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
      });

  /// Returns backup JSON or null if none exists.
  Future<String?> download() => _withDrive((api) async {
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
      });
}
