import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../db.dart';
import '../l10n.dart';
import '../services/backup_service.dart';
import '../services/drive_service.dart';
import '../services/gemini_service.dart';
import '../state.dart';
import '../widgets/common.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  /// true when pushed as a separate route (shows back button).
  final bool standalone;
  const SettingsScreen({super.key, this.standalone = false});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;

  /// Runs [job] with a busy indicator and shows errors as a snackbar.
  Future<void> _run(Future<void> Function() job, {String? errorPrefix}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } catch (e) {
      if (mounted) {
        showSnack(context, '${errorPrefix ?? 'Error'}: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _backupFileName() =>
      'calosnap_backup_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.json';

  // ---------------- AI ----------------

  Future<void> _editGemini() async {
    final state = context.read<AppState>();
    final keyCtrl = TextEditingController(text: state.geminiApiKey);
    final modelCtrl = TextEditingController(text: state.geminiModel);
    var obscure = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(ctx.t('aiSettings')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: keyCtrl,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: ctx.t('apiKey'),
                  suffixIcon: IconButton(
                    icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setD(() => obscure = !obscure),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(ctx.t('apiKeyHelp'), style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: 12),
              TextField(
                controller: modelCtrl,
                decoration: InputDecoration(
                  labelText: ctx.t('model'),
                  hintText: kDefaultGeminiModel,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('save'))),
          ],
        ),
      ),
    );
    if (ok == true) {
      await state.setGemini(key: keyCtrl.text, model: modelCtrl.text);
    }
  }

  Future<void> _testGemini() => _run(() async {
        final state = context.read<AppState>();
        await GeminiService(apiKey: state.geminiApiKey, model: state.geminiModel).test();
        if (mounted) showSnack(context, context.tRead('keyOk'));
      }, errorPrefix: context.tRead('analyzeFailed'));

  // ---------------- File export / import ----------------

  Future<void> _export() => _run(() async {
        final json = await BackupService.buildBackupJson(context.read<AppState>());
        final uri = await FilePicker.saveFile(
          fileName: _backupFileName(),
          bytes: Uint8List.fromList(utf8.encode(json)),
          mimeType: 'application/json',
        );
        if (uri != null && mounted) showSnack(context, context.tRead('exported'));
      });

  Future<void> _share() => _run(() async {
        final json = await BackupService.buildBackupJson(context.read<AppState>());
        final dir = await getTemporaryDirectory();
        final f = File(p.join(dir.path, _backupFileName()));
        await f.writeAsString(json);
        await SharePlus.instance.share(ShareParams(
          files: [XFile(f.path, mimeType: 'application/json')],
          subject: 'CaloSnap backup',
        ));
      });

  Future<bool?> _askImportMode() => showDialog<bool>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(ctx.t('importMode')),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, false),
              child: ListTile(leading: const Icon(Icons.merge), title: Text(ctx.t('importMerge'))),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, true),
              child: ListTile(
                  leading: const Icon(Icons.warning_amber), title: Text(ctx.t('importReplace'))),
            ),
          ],
        ),
      );

  Future<void> _import() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty || !mounted) return;
    final String text;
    Map<String, dynamic> data;
    try {
      text = utf8.decode(await files.first.xFile.readAsBytes());
      data = BackupService.decode(text);
    } catch (_) {
      if (mounted) showSnack(context, context.tRead('invalidFile'), error: true);
      return;
    }
    final replace = await _askImportMode();
    if (replace == null || !mounted) return;
    await _run(() async {
      final n = await BackupService.apply(context.read<AppState>(), data, replace: replace);
      if (mounted) showSnack(context, context.tRead('imported', {'n': n}));
    });
  }

  // ---------------- Google Drive ----------------

  Future<void> _driveConnect() => _run(() async {
        final email = await DriveService.instance.connect();
        if (mounted) await context.read<AppState>().setDriveInfo(email: email);
      }, errorPrefix: context.tRead('driveError'));

  Future<void> _driveDisconnect() => _run(() async {
        await DriveService.instance.disconnect();
        if (mounted) await context.read<AppState>().setDriveInfo(email: null);
      }, errorPrefix: context.tRead('driveError'));

  Future<void> _driveUpload() => _run(() async {
        final state = context.read<AppState>();
        await DriveService.instance.upload(await BackupService.buildBackupJson(state));
        await state.setDriveInfo(
            email: state.driveEmail, lastSync: DateTime.now().millisecondsSinceEpoch);
        if (mounted) showSnack(context, context.tRead('driveUploaded'));
      }, errorPrefix: context.tRead('driveError'));

  Future<void> _driveRestore() async {
    final replace = await _askImportMode();
    if (replace == null || !mounted) return;
    await _run(() async {
      final state = context.read<AppState>();
      final json = await DriveService.instance.download();
      if (json == null) {
        if (mounted) showSnack(context, context.tRead('driveNoBackup'), error: true);
        return;
      }
      final n = await BackupService.apply(state, BackupService.decode(json), replace: replace);
      await state.setDriveInfo(
          email: state.driveEmail, lastSync: DateTime.now().millisecondsSinceEpoch);
      if (mounted) showSnack(context, context.tRead('imported', {'n': n}));
    }, errorPrefix: context.tRead('driveError'));
  }

  /// Two-way sync: download & merge remote, then upload merged result.
  Future<void> _driveSync() => _run(() async {
        final state = context.read<AppState>();
        var n = 0;
        final json = await DriveService.instance.download();
        if (json != null) {
          n = await BackupService.apply(state, BackupService.decode(json));
        }
        await DriveService.instance.upload(await BackupService.buildBackupJson(state));
        await state.setDriveInfo(
            email: state.driveEmail, lastSync: DateTime.now().millisecondsSinceEpoch);
        if (mounted) showSnack(context, context.tRead('driveSynced', {'n': n}));
      }, errorPrefix: context.tRead('driveError'));

  // ---------------- Other ----------------

  Future<void> _clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(ctx.t('clearData')),
        content: Text(ctx.t('clearConfirm')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.t('delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await AppDatabase.instance.clearAll();
    if (mounted) await context.read<AppState>().dataChanged();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final lastSync = state.lastDriveSync == null
        ? '-'
        : DateFormat.yMd(state.languageCode)
            .add_Hm()
            .format(DateTime.fromMillisecondsSinceEpoch(state.lastDriveSync!));
    final driveOn = state.driveEmail != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.t('navSettings')),
        automaticallyImplyLeading: widget.standalone,
        bottom: _busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4), child: LinearProgressIndicator())
            : null,
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            Card(
              child: ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(state.profile?.name.isNotEmpty == true
                    ? state.profile!.name
                    : context.t('profile')),
                subtitle: Text('${context.t('dailyGoal')}: ${state.dailyGoal} kcal'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => const ProfileScreen())),
              ),
            ),
            SectionTitle(context.t('general')),
            Card(
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.language),
                  title: Text(context.t('language')),
                  trailing: SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'vi', label: Text('VI')),
                      ButtonSegment(value: 'en', label: Text('EN')),
                    ],
                    selected: {state.languageCode},
                    onSelectionChanged: (s) => state.setLanguage(s.first),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.brightness_6_outlined),
                  title: Text(context.t('theme')),
                  trailing: DropdownButton<ThemeMode>(
                    value: state.themeMode,
                    underline: const SizedBox(),
                    items: [
                      DropdownMenuItem(value: ThemeMode.system, child: Text(context.t('themeSystem'))),
                      DropdownMenuItem(value: ThemeMode.light, child: Text(context.t('themeLight'))),
                      DropdownMenuItem(value: ThemeMode.dark, child: Text(context.t('themeDark'))),
                    ],
                    onChanged: (m) => state.setTheme(m!),
                  ),
                ),
              ]),
            ),
            SectionTitle(context.t('aiSettings')),
            Card(
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.key),
                  title: Text(context.t('apiKey')),
                  subtitle: Text(state.geminiApiKey.isEmpty
                      ? context.t('notSet')
                      : '••••${state.geminiApiKey.substring(state.geminiApiKey.length - 4)}  •  ${state.geminiModel}'),
                  trailing: const Icon(Icons.edit),
                  onTap: _editGemini,
                ),
                ListTile(
                  leading: const Icon(Icons.wifi_tethering),
                  title: Text(context.t('testKey')),
                  enabled: state.geminiApiKey.isNotEmpty,
                  onTap: _testGemini,
                ),
              ]),
            ),
            SectionTitle(context.t('data')),
            Card(
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.file_upload_outlined),
                  title: Text(context.t('exportData')),
                  onTap: _export,
                ),
                ListTile(
                  leading: const Icon(Icons.share_outlined),
                  title: Text(context.t('shareBackup')),
                  onTap: _share,
                ),
                ListTile(
                  leading: const Icon(Icons.file_download_outlined),
                  title: Text(context.t('importData')),
                  onTap: _import,
                ),
              ]),
            ),
            SectionTitle(context.t('googleDrive')),
            Card(
              child: Column(children: [
                ListTile(
                  leading: Icon(Icons.add_to_drive,
                      color: driveOn ? Theme.of(context).colorScheme.primary : null),
                  title: Text(driveOn ? state.driveEmail! : context.t('driveNotConnected')),
                  subtitle: Text(driveOn
                      ? '${context.t('lastSync')}: $lastSync'
                      : context.t('driveSetupHint')),
                  trailing: driveOn
                      ? TextButton(
                          onPressed: _driveDisconnect, child: Text(context.t('driveDisconnect')))
                      : FilledButton.tonal(
                          onPressed: _driveConnect, child: Text(context.t('driveConnect'))),
                ),
                if (driveOn) ...[
                  ListTile(
                    leading: const Icon(Icons.sync),
                    title: Text(context.t('driveSync')),
                    subtitle: Text(context.t('driveSyncSub')),
                    onTap: _driveSync,
                  ),
                  ListTile(
                    leading: const Icon(Icons.cloud_upload_outlined),
                    title: Text(context.t('driveUpload')),
                    onTap: _driveUpload,
                  ),
                  ListTile(
                    leading: const Icon(Icons.cloud_download_outlined),
                    title: Text(context.t('driveDownload')),
                    onTap: _driveRestore,
                  ),
                ],
              ]),
            ),
            SectionTitle(context.t('dangerZone')),
            Card(
              child: Column(children: [
                ListTile(
                  leading: Icon(Icons.delete_forever, color: Theme.of(context).colorScheme.error),
                  title: Text(context.t('clearData'),
                      style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  onTap: _clearAll,
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: Text(context.t('about')),
                  onTap: () => showAboutDialog(
                    context: context,
                    applicationName: 'CaloSnap',
                    applicationVersion: '1.0.0',
                    applicationLegalese: 'Calorie tracker with AI food recognition (Gemini).',
                  ),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
