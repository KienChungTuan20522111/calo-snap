import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../db.dart';
import '../l10n.dart';
import '../services/backup_service.dart';
import '../services/drive_service.dart';
import '../services/gemini_service.dart';
import '../services/widget_service.dart';
import '../state.dart';
import '../widgets/common.dart';
import 'profile_screen.dart';

class SettingsScreen extends StatefulWidget {
  final bool standalone;
  const SettingsScreen({super.key, this.standalone = false});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _busy = false;

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) showSnack(context, url);
    }
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) showSnack(context, context.tRead('copied'));
  }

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

  Future<void> _runDrive(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } on DriveAuthException catch (e) {
      if (!mounted) return;
      switch (e.kind) {
        case DriveErrorKind.canceled:
          showSnack(context, context.tRead('driveCanceled'));
        case DriveErrorKind.unregisteredOAuth:
          await _showDriveSetupSheet(showUnregisteredBanner: true);
        case DriveErrorKind.apiDisabled:
          await _showDriveQuickFixDialog(
            message: context.tRead('driveApiDisabledMsg'),
            btnLabel: context.tRead('driveStep1Btn'),
            url:
                'https://console.cloud.google.com/apis/library/drive.googleapis.com',
          );
        case DriveErrorKind.accessDenied:
          await _showDriveQuickFixDialog(
            message: context.tRead('driveAccessDeniedMsg'),
            btnLabel: context.tRead('driveStep3Btn'),
            url: 'https://console.cloud.google.com/auth/audience',
          );
        case DriveErrorKind.network:
        case DriveErrorKind.other:
          showSnack(
            context,
            '${context.tRead('driveError')}: ${e.raw}',
            error: true,
          );
      }
    } catch (e) {
      if (mounted) {
        showSnack(context, '${context.tRead('driveError')}: $e', error: true);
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
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            ctx.t('aiSettings'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: keyCtrl,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: ctx.t('apiKey'),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscure
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                      ),
                      onPressed: () => setD(() => obscure = !obscure),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  ctx.t('apiKeyHelp'),
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () =>
                      _openUrl('https://aistudio.google.com/apikey'),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text(ctx.t('getApiKeyBtn')),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: modelCtrl,
                  decoration: InputDecoration(
                    labelText: ctx.t('model'),
                    hintText: kDefaultGeminiModel,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(ctx.t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(ctx.t('saveShort')),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await state.setGemini(key: keyCtrl.text, model: modelCtrl.text);
    }
  }

  Future<void> _testGemini() => _run(
        () async {
          final state = context.read<AppState>();
          await GeminiService(
            apiKey: state.geminiApiKey,
            model: state.geminiModel,
          ).test();
          if (mounted) showSnack(context, context.tRead('keyOk'));
        },
        errorPrefix: context.tRead('analyzeFailed'),
      );

  // ---------------- File export / import ----------------

  Future<void> _export() => _run(() async {
        final json =
            await BackupService.buildBackupJson(context.read<AppState>());
        final uri = await FilePicker.saveFile(
          fileName: _backupFileName(),
          bytes: Uint8List.fromList(utf8.encode(json)),
          mimeType: 'application/json',
        );
        if (uri != null && mounted) {
          showSnack(context, context.tRead('exported'));
        }
      });

  Future<void> _share() => _run(() async {
        final json =
            await BackupService.buildBackupJson(context.read<AppState>());
        final dir = await getTemporaryDirectory();
        final f = File(p.join(dir.path, _backupFileName()));
        await f.writeAsString(json);
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(f.path, mimeType: 'application/json')],
            subject: 'CaloSnap backup',
          ),
        );
      });

  Future<bool?> _askImportMode() => showDialog<bool>(
        context: context,
        builder: (ctx) => SimpleDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            ctx.t('importMode'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          children: [
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, false),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const IconBadge(
                  icon: Icons.merge_rounded,
                  color: Color(0xFF10B981),
                  size: 38,
                ),
                title: Text(
                  ctx.t('importMerge'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, true),
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const IconBadge(
                  icon: Icons.warning_amber_rounded,
                  color: Color(0xFFF59E0B),
                  size: 38,
                ),
                title: Text(
                  ctx.t('importReplace'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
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
      final n = await BackupService.apply(
        context.read<AppState>(),
        data,
        replace: replace,
      );
      if (mounted) showSnack(context, context.tRead('imported', {'n': n}));
    });
  }

  // ---------------- Google Drive ----------------

  Future<void> _showDriveQuickFixDialog({
    required String message,
    required String btnLabel,
    required String url,
  }) =>
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            ctx.t('googleDrive'),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(ctx.t('close')),
            ),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _openUrl(url);
              },
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(btnLabel),
            ),
          ],
        ),
      );

  Future<void> _showDriveSetupSheet({bool showUnregisteredBanner = false}) async {
    final info = await DriveService.instance.getSigningInfo();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const IconBadge(
                      icon: Icons.add_to_drive_rounded,
                      color: Color(0xFF0EA5E9),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        ctx.t('driveSetupTitle'),
                        style: Theme.of(ctx)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (showUnregisteredBanner)
                  Container(
                    padding: const EdgeInsets.all(12),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: cs.tertiaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: cs.onTertiaryContainer,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            ctx.t('driveUnregisteredMsg'),
                            style: TextStyle(
                              fontSize: 13,
                              color: cs.onTertiaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Text(
                  ctx.t('driveStep1'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () => _openUrl(
                    'https://console.cloud.google.com/apis/library/drive.googleapis.com',
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: Text(ctx.t('driveStep1Btn')),
                ),
                const SizedBox(height: 14),
                Text(
                  ctx.t('driveStep2'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                _copyField(ctx, ctx.t('packageNameLabel'), info.packageName),
                const SizedBox(height: 8),
                _copyField(ctx, ctx.t('sha1Label'), info.sha1),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _openUrl(
                    'https://console.cloud.google.com/apis/credentials/oauthclient',
                  ),
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: Text(ctx.t('driveStep2Btn')),
                ),
                const SizedBox(height: 14),
                Text(
                  ctx.t('driveStep3'),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () =>
                      _openUrl('https://console.cloud.google.com/auth/audience'),
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: Text(ctx.t('driveStep3Btn')),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _driveConnect();
                    },
                    icon: const Icon(Icons.login_rounded),
                    label: Text(ctx.t('driveConnect')),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _copyField(BuildContext ctx, String label, String value) {
    final cs = Theme.of(ctx).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  value,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: ctx.t('copy'),
            onPressed: () => _copy(value),
            icon: Icon(Icons.copy_rounded, size: 19, color: cs.primary),
          ),
        ],
      ),
    );
  }

  Future<void> _driveConnect() => _runDrive(() async {
        final email = await DriveService.instance.connect();
        if (mounted) {
          await context.read<AppState>().setDriveInfo(email: email);
          if (mounted) showSnack(context, '${context.tRead('driveConnected')}: $email');
        }
      });

  Future<void> _driveDisconnect() => _runDrive(() async {
        await DriveService.instance.disconnect();
        if (mounted) await context.read<AppState>().setDriveInfo(email: null);
      });

  Future<void> _driveUpload() => _runDrive(() async {
        final state = context.read<AppState>();
        await DriveService.instance
            .upload(await BackupService.buildBackupJson(state));
        await state.setDriveInfo(
          email: state.driveEmail ?? 'Google Drive',
          lastSync: DateTime.now().millisecondsSinceEpoch,
        );
        if (mounted) showSnack(context, context.tRead('driveUploaded'));
      });

  Future<void> _driveRestore() async {
    final replace = await _askImportMode();
    if (replace == null || !mounted) return;
    await _runDrive(() async {
      final state = context.read<AppState>();
      final json = await DriveService.instance.download();
      if (json == null) {
        if (mounted) {
          showSnack(context, context.tRead('driveNoBackup'), error: true);
        }
        return;
      }
      final n = await BackupService.apply(
        state,
        BackupService.decode(json),
        replace: replace,
      );
      await state.setDriveInfo(
        email: state.driveEmail ?? 'Google Drive',
        lastSync: DateTime.now().millisecondsSinceEpoch,
      );
      if (mounted) showSnack(context, context.tRead('imported', {'n': n}));
    });
  }

  Future<void> _driveSync() => _runDrive(() async {
        final state = context.read<AppState>();
        var n = 0;
        final json = await DriveService.instance.download();
        if (json != null) {
          n = await BackupService.apply(state, BackupService.decode(json));
        }
        await DriveService.instance
            .upload(await BackupService.buildBackupJson(state));
        await state.setDriveInfo(
          email: state.driveEmail ?? 'Google Drive',
          lastSync: DateTime.now().millisecondsSinceEpoch,
        );
        if (mounted) showSnack(context, context.tRead('driveSynced', {'n': n}));
      });

  // ---------------- Other ----------------

  Future<void> _clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(ctx.t('clearData')),
        content: Text(ctx.t('clearConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.t('cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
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
    final cs = Theme.of(context).colorScheme;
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
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          children: [
            // Profile Hero Banner
            Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                ),
                child: Ink(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: heroGradient(context),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.person_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              state.profile?.name.isNotEmpty == true
                                  ? state.profile!.name
                                  : context.t('profile'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 17,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${context.t('dailyGoal')}: ${state.dailyGoal} kcal',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.88),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            SectionTitle(context.t('widgetSection')),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const IconBadge(
                      icon: Icons.widgets_rounded,
                      color: Color(0xFF10B981),
                      size: 40,
                    ),
                    title: Text(
                      context.t('pinWidget'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(context.t('pinWidgetSub')),
                    trailing: const Icon(Icons.add_to_home_screen_rounded),
                    onTap: () async {
                      await WidgetService.instance.syncToday(state);
                      final ok = await WidgetService.instance.pinToHomeScreen();
                      if (!context.mounted) return;
                      showSnack(
                        context,
                        context.tRead(
                          ok ? 'pinWidgetRequested' : 'pinWidgetUnsupported',
                        ),
                      );
                    },
                  ),
                  SwitchListTile(
                    secondary: const IconBadge(
                      icon: Icons.bolt_rounded,
                      color: Color(0xFFF59E0B),
                      size: 40,
                    ),
                    value: state.quickAutoSave,
                    onChanged: (v) => state.setQuickAutoSave(v),
                    title: Text(
                      context.t('quickAutoSaveTitle'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(context.t('quickAutoSaveSub')),
                  ),
                ],
              ),
            ),

            SectionTitle(context.t('aiSettings')),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const IconBadge(
                      icon: Icons.auto_awesome_rounded,
                      color: kAiViolet,
                      size: 40,
                    ),
                    title: Text(
                      context.t('apiKey'),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      state.geminiApiKey.isEmpty
                          ? context.t('notSet')
                          : '••••${state.geminiApiKey.substring(state.geminiApiKey.length > 4 ? state.geminiApiKey.length - 4 : 0)}  •  ${state.geminiModel}',
                    ),
                    trailing: const Icon(Icons.edit_rounded, size: 20),
                    onTap: _editGemini,
                  ),
                  ListTile(
                    leading: const IconBadge(
                      icon: Icons.wifi_tethering_rounded,
                      color: Color(0xFF10B981),
                      size: 40,
                    ),
                    title: Text(
                      context.t('testKey'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    enabled: state.geminiApiKey.isNotEmpty,
                    onTap: _testGemini,
                  ),
                ],
              ),
            ),

            SectionTitle(context.t('googleDrive')),
            // Full-width spacious Google Drive card (never squished!)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconBadge(
                          icon: Icons.add_to_drive_rounded,
                          color: driveOn
                              ? const Color(0xFF10B981)
                              : const Color(0xFF0EA5E9),
                          size: 44,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      driveOn
                                          ? state.driveEmail!
                                          : context.t('driveNotConnected'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15.5,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  MacroPill(
                                    text: context.t(
                                      driveOn
                                          ? 'driveConnected'
                                          : 'notSet',
                                    ),
                                    color: driveOn
                                        ? const Color(0xFF10B981)
                                        : const Color(0xFF64748B),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                driveOn
                                    ? '${context.t('lastSync')}: $lastSync'
                                    : context.t('driveDesc'),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (!driveOn) ...[
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _driveConnect,
                          icon: const Icon(Icons.login_rounded),
                          label: Text(context.t('driveConnect')),
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => _showDriveSetupSheet(),
                          icon: const Icon(Icons.help_outline_rounded, size: 18),
                          label: Text(context.t('driveSetupBtn')),
                        ),
                      ),
                    ] else ...[
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _driveSync,
                          icon: const Icon(Icons.sync_rounded),
                          label: Text(context.t('driveSync')),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _driveUpload,
                              icon: const Icon(
                                Icons.cloud_upload_outlined,
                                size: 18,
                              ),
                              label: Text(context.t('driveUpload')),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _driveRestore,
                              icon: const Icon(
                                Icons.cloud_download_outlined,
                                size: 18,
                              ),
                              label: Text(context.t('driveDownload')),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TextButton.icon(
                            onPressed: () => _showDriveSetupSheet(),
                            icon:
                                const Icon(Icons.info_outline_rounded, size: 16),
                            label: Text(context.t('driveSetupBtn')),
                          ),
                          TextButton(
                            onPressed: _driveDisconnect,
                            style: TextButton.styleFrom(
                              foregroundColor: cs.error,
                            ),
                            child: Text(context.t('driveDisconnect')),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),

            SectionTitle(context.t('data')),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const IconBadge(
                      icon: Icons.file_upload_outlined,
                      color: Color(0xFF10B981),
                      size: 40,
                    ),
                    title: Text(
                      context.t('exportData'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onTap: _export,
                  ),
                  ListTile(
                    leading: const IconBadge(
                      icon: Icons.share_outlined,
                      color: Color(0xFF0EA5E9),
                      size: 40,
                    ),
                    title: Text(
                      context.t('shareBackup'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onTap: _share,
                  ),
                  ListTile(
                    leading: const IconBadge(
                      icon: Icons.file_download_outlined,
                      color: Color(0xFFF59E0B),
                      size: 40,
                    ),
                    title: Text(
                      context.t('importData'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onTap: _import,
                  ),
                ],
              ),
            ),

            SectionTitle(context.t('general')),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const IconBadge(
                      icon: Icons.language_rounded,
                      color: Color(0xFF6366F1),
                      size: 40,
                    ),
                    title: Text(
                      context.t('language'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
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
                    leading: const IconBadge(
                      icon: Icons.dark_mode_outlined,
                      color: Color(0xFFF97316),
                      size: 40,
                    ),
                    title: Text(
                      context.t('theme'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: DropdownButton<ThemeMode>(
                      value: state.themeMode,
                      underline: const SizedBox(),
                      items: [
                        DropdownMenuItem(
                          value: ThemeMode.system,
                          child: Text(context.t('themeSystem')),
                        ),
                        DropdownMenuItem(
                          value: ThemeMode.light,
                          child: Text(context.t('themeLight')),
                        ),
                        DropdownMenuItem(
                          value: ThemeMode.dark,
                          child: Text(context.t('themeDark')),
                        ),
                      ],
                      onChanged: (m) => state.setTheme(m!),
                    ),
                  ),
                ],
              ),
            ),

            SectionTitle(context.t('dangerZone')),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: IconBadge(
                      icon: Icons.delete_forever_rounded,
                      color: cs.error,
                      size: 40,
                    ),
                    title: Text(
                      context.t('clearData'),
                      style: TextStyle(
                        color: cs.error,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onTap: _clearAll,
                  ),
                  ListTile(
                    leading: const IconBadge(
                      icon: Icons.info_outline_rounded,
                      color: Color(0xFF64748B),
                      size: 40,
                    ),
                    title: Text(
                      context.t('about'),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text('CaloSnap v1.2.0'),
                    onTap: () => showAboutDialog(
                      context: context,
                      applicationName: 'CaloSnap',
                      applicationVersion: '1.2.0',
                      applicationLegalese:
                          'AI Calorie & Weight Tracker powered by Google Gemini.',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
