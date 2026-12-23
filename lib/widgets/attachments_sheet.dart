import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';

import '../api.dart';
import '../control_text.dart';
import '../models.dart';
import '../theme.dart';

/// Bottom sheet for attaching files to the next message. Two storages:
///  * **User storage** — files uploaded from this phone and kept on the PC;
///    browsing and uploading need the `userFiles` permission.
///  * **Host storage** — folders and files on the PC itself; browsing needs
///    the `hostFiles` permission.
class AttachmentsSheet extends StatefulWidget {
  const AttachmentsSheet({
    super.key,
    required this.client,
    required this.alreadyAttached,
    required this.maxAttachments,
    required this.onAttach,
    required this.onDetach,
  });

  final ApiClient client;

  /// Keys (`UploadedFile.key`) already waiting in the composer.
  final Set<String> alreadyAttached;
  final int maxAttachments;

  /// Adds the file to the pending attachments; returns false when the limit is reached.
  final bool Function(UploadedFile file) onAttach;

  /// Removes a file from the pending attachments (e.g. it was deleted from storage).
  final void Function(UploadedFile file) onDetach;

  @override
  State<AttachmentsSheet> createState() => _AttachmentsSheetState();
}

class _AttachmentsSheetState extends State<AttachmentsSheet> {
  static const int _maxUploadBytes = 25 * 1024 * 1024;

  late final Set<String> _attached = {...widget.alreadyAttached};
  int _tab = 0;

  // User storage
  List<UploadedFile>? _userFiles;
  bool _userLoading = false;
  String? _userError;
  bool _uploading = false;
  String? _removingId;

  // Host storage
  HostListing? _listing;
  bool _hostLoading = false;
  String? _hostError;

  bool get _canUser => widget.client.can('userFiles');
  bool get _canHost => widget.client.can('hostFiles');

  @override
  void initState() {
    super.initState();
    _tab = _canUser ? 0 : (_canHost ? 1 : 0);
    if (_canUser) _loadUserFiles();
    if (_canHost) _loadHost(null);
  }

  // ---- data -----------------------------------------------------------------

  Future<void> _loadUserFiles() async {
    setState(() {
      _userLoading = true;
      _userError = null;
    });
    try {
      final files = await widget.client.userFiles();
      if (!mounted) return;
      setState(() {
        _userFiles = files;
        _userLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _userError = e.message;
        _userLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _userError = 'Could not load the user storage';
        _userLoading = false;
      });
    }
  }

  Future<void> _loadHost(String? path) async {
    setState(() {
      _hostLoading = true;
      _hostError = null;
    });
    try {
      final listing = await widget.client.hostFiles(path: path);
      if (!mounted) return;
      setState(() {
        _listing = listing;
        _hostLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _hostError = e.message;
        _hostLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hostError = 'Could not list the folder on the PC';
        _hostLoading = false;
      });
    }
  }

  // ---- actions --------------------------------------------------------------

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _attach(UploadedFile f) {
    if (_attached.contains(f.key)) return;
    final ok = widget.onAttach(f);
    if (ok) {
      setState(() => _attached.add(f.key));
    } else {
      _snack('Up to ${widget.maxAttachments} attachments per message');
    }
  }

  Future<void> _uploadFromPhone() async {
    if (_uploading) return;
    List<PlatformFile> picked;
    try {
      picked = await FilePicker.pickFiles(dialogTitle: 'Upload to user storage');
    } catch (_) {
      _snack('Could not open the file picker');
      return;
    }
    if (!mounted || picked.isEmpty) return;
    setState(() => _uploading = true);
    for (final f in picked) {
      try {
        final bytes = await f.readAsBytes();
        if (bytes.isEmpty) {
          _snack('${f.name}: the file is empty');
          continue;
        }
        if (bytes.length > _maxUploadBytes) {
          _snack('${f.name}: larger than 25 MB');
          continue;
        }
        final up = await widget.client.uploadFile(
          name: f.name,
          bytes: bytes,
          mime: mimeTypeForName(f.name),
        );
        if (!mounted) return;
        setState(() => _userFiles = [up, ...?_userFiles]);
        _attach(up);
      } on ApiException catch (e) {
        _snack('${f.name}: ${e.message}');
      } catch (_) {
        _snack('${f.name}: upload failed');
      }
    }
    if (mounted) setState(() => _uploading = false);
  }

  Future<void> _removeUserFile(UploadedFile f) async {
    if (_removingId != null) return;
    setState(() => _removingId = f.id);
    try {
      await widget.client.removeUserFile(f.id);
      if (!mounted) return;
      if (_attached.remove(f.key)) widget.onDetach(f);
      setState(() {
        _userFiles = (_userFiles ?? const []).where((x) => x.id != f.id).toList();
        _removingId = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _removingId = null);
      _snack(e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _removingId = null);
      _snack('Could not delete the file from the user storage');
    }
  }

  // ---- UI -------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final maxH = MediaQuery.of(context).size.height * 0.84;
    final canAny = _canUser || _canHost;
    return SafeArea(
      top: false,
      child: Container(
        key: const ValueKey('attach-sheet'),
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: const BoxDecoration(
          color: BColor.panel,
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          border: Border(top: BorderSide(color: BColor.borderHi)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: BColor.borderHi, borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 6),
              child: Row(
                children: [
                  const Icon(Icons.attach_file_rounded, size: 19, color: BColor.dim),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Attach files',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: BColor.text),
                    ),
                  ),
                  if (_attached.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: BColor.chip, borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        '${_attached.length} of ${widget.maxAttachments}',
                        style: const TextStyle(fontSize: 11.5, color: BColor.dim),
                      ),
                    ),
                  IconButton(
                    tooltip: tr(context, 'Close'),
                    icon: const Icon(Icons.close_rounded, size: 21, color: BColor.dim),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            if (!canAny)
              const _NoStorageAccess()
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: _StorageTab(
                        key: const ValueKey('attach-tab-user'),
                        icon: Icons.phone_android_rounded,
                        label: 'User storage',
                        selected: _tab == 0,
                        enabled: _canUser,
                        onTap: () => setState(() => _tab = 0),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _StorageTab(
                        key: const ValueKey('attach-tab-host'),
                        icon: Icons.computer_rounded,
                        label: 'Host storage',
                        selected: _tab == 1,
                        enabled: _canHost,
                        onTap: () => setState(() => _tab = 1),
                      ),
                    ),
                  ],
                ),
              ),
              Flexible(child: _tab == 0 ? _buildUserTab() : _buildHostTab()),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildUserTab() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: OutlinedButton.icon(
            key: const ValueKey('attach-upload'),
            onPressed: _uploading ? null : _uploadFromPhone,
            icon: _uploading
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.upload_file_rounded, size: 18),
            label: Text(_uploading ? 'Uploading…' : 'Upload from this phone'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(42)),
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 2, 16, 8),
          child: Text(
            'Files stay on the PC for a week and can be attached to any task.',
            style: TextStyle(fontSize: 12, color: BColor.muted),
          ),
        ),
        Flexible(child: _buildUserList()),
      ],
    );
  }

  Widget _buildUserList() {
    final files = _userFiles;
    if (files == null && _userLoading) {
      return const SizedBox(height: 140, child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
    }
    if (files == null && _userError != null) {
      return _SheetMessage(
        icon: Icons.cloud_off_rounded,
        title: _userError!,
        actionLabel: 'Retry',
        onAction: _loadUserFiles,
      );
    }
    if (files == null || files.isEmpty) {
      return const _SheetMessage(
        icon: Icons.folder_open_rounded,
        title: 'User storage is empty',
        subtitle: 'Upload a file from this phone — it will be attached to your next message and kept here.',
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
      itemCount: files.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 46),
      itemBuilder: (context, i) {
        final f = files[i];
        final attached = _attached.contains(f.key);
        return _FileTile(
          key: ValueKey('attach-user-${f.id}'),
          icon: _iconForMime(f.mime),
          name: f.name,
          subtitle: _fileMeta(f.size, f.createdAt),
          attached: attached,
          onTap: () => _attach(f),
          trailing: _removingId == f.id
              ? const SizedBox(width: 36, height: 36, child: Padding(padding: EdgeInsets.all(9), child: CircularProgressIndicator(strokeWidth: 2)))
              : IconButton(
                  tooltip: tr(context, 'Delete from storage'),
                  icon: const Icon(Icons.delete_outline_rounded, size: 19, color: BColor.muted),
                  onPressed: _removingId != null ? null : () => _removeUserFile(f),
                ),
        );
      },
    );
  }

  Widget _buildHostTab() {
    final l = _listing;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_hostLoading) const LinearProgressIndicator(minHeight: 2),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 2),
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('attach-host-up'),
                tooltip: tr(context, 'Up one folder'),
                icon: const Icon(Icons.arrow_upward_rounded, size: 20, color: BColor.dim),
                onPressed: (l?.parent != null && !_hostLoading) ? () => _loadHost(l!.parent) : null,
              ),
              Expanded(
                child: Text(
                  l?.path ?? 'Home',
                  key: const ValueKey('attach-host-path'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5, color: BColor.dim),
                ),
              ),
              IconButton(
                tooltip: tr(context, 'Refresh'),
                icon: const Icon(Icons.refresh_rounded, size: 20, color: BColor.dim),
                onPressed: _hostLoading ? null : () => _loadHost(l?.path),
              ),
            ],
          ),
        ),
        if (l != null && l.roots.isNotEmpty)
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: l.roots.length,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, i) {
                final r = l.roots[i];
                final current = r.path == l.path;
                return _RootChip(label: r.name, active: current, onTap: () => _loadHost(r.path));
              },
            ),
          ),
        const SizedBox(height: 6),
        Flexible(child: _buildHostList()),
      ],
    );
  }

  Widget _buildHostList() {
    final l = _listing;
    if (_hostError != null && l == null) {
      return _SheetMessage(
        icon: Icons.folder_off_outlined,
        title: _hostError!,
        actionLabel: 'Retry',
        onAction: () => _loadHost(null),
      );
    }
    if (l == null) {
      return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
    }
    if (_hostError != null) {
      return _SheetMessage(
        icon: Icons.folder_off_outlined,
        title: _hostError!,
        actionLabel: 'Back',
        onAction: () => _loadHost(l.parent),
      );
    }
    if (l.entries.isEmpty) {
      return const _SheetMessage(
        icon: Icons.folder_open_rounded,
        title: 'This folder is empty',
        subtitle: 'Pick another folder on the left or go up.',
      );
    }
    return ListView.separated(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
      itemCount: l.entries.length + (l.truncated ? 1 : 0),
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 46),
      itemBuilder: (context, i) {
        if (i >= l.entries.length) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Showing the first 500 entries — open a subfolder to see the rest.',
              style: TextStyle(fontSize: 12, color: BColor.muted),
            ),
          );
        }
        final e = l.entries[i];
        if (e.isDir) {
          return _FileTile(
            key: ValueKey('attach-host-dir-${e.name}'),
            icon: Icons.folder_rounded,
            iconColor: BColor.amber,
            name: e.name,
            subtitle: 'Folder',
            attached: false,
            showAddState: false,
            chevron: true,
            onTap: _hostLoading ? null : () => _loadHost(e.path),
          );
        }
        final hostFile = UploadedFile.host(path: e.path, name: e.name, size: e.size, mime: e.mime);
        final attached = _attached.contains(hostFile.key);
        return _FileTile(
          key: ValueKey('attach-host-file-${e.name}'),
          icon: _iconForMime(e.mime),
          name: e.name,
          subtitle: formatFileSize(e.size),
          attached: attached,
          onTap: () => _attach(hostFile),
        );
      },
    );
  }
}

String _fileMeta(int size, int createdAt) {
  final s = formatFileSize(size);
  if (createdAt <= 0) return s;
  return '$s · ${formatAgo(createdAt)}';
}

IconData _iconForMime(String mime) {
  final m = mime.toLowerCase();
  if (m.startsWith('image/')) return Icons.image_outlined;
  if (m == 'application/pdf') return Icons.picture_as_pdf_outlined;
  if (m.startsWith('audio/')) return Icons.audio_file_outlined;
  if (m.startsWith('video/')) return Icons.video_file_outlined;
  if (m.startsWith('text/')) return Icons.description_outlined;
  if (m.contains('zip') || m.contains('compressed') || m.contains('rar') || m.contains('tar')) return Icons.folder_zip_outlined;
  if (m.contains('word')) return Icons.article_outlined;
  if (m.contains('sheet') || m.contains('excel')) return Icons.table_chart_outlined;
  if (m.contains('presentation') || m.contains('powerpoint')) return Icons.slideshow_outlined;
  return Icons.insert_drive_file_outlined;
}

class _StorageTab extends StatelessWidget {
  const _StorageTab({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = !enabled ? BColor.muted : (selected ? BColor.text : BColor.dim);
    return Material(
      color: selected ? BColor.accentSoft : BColor.panelHi,
      borderRadius: BorderRadius.circular(11),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: selected ? BColor.accent.withValues(alpha: 0.55) : BColor.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(enabled ? icon : Icons.lock_outline_rounded, size: 16, color: fg),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RootChip extends StatelessWidget {
  const _RootChip({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: active ? BColor.accentSoft : BColor.chip,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.folder_outlined, size: 14, color: active ? BColor.link : BColor.dim),
              const SizedBox(width: 5),
              Text(label, style: TextStyle(fontSize: 12.5, color: active ? BColor.text : BColor.dim)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FileTile extends StatelessWidget {
  const _FileTile({
    super.key,
    required this.icon,
    required this.name,
    required this.subtitle,
    required this.attached,
    required this.onTap,
    this.iconColor = BColor.dim,
    this.trailing,
    this.chevron = false,
    this.showAddState = true,
  });

  final IconData icon;
  final Color iconColor;
  final String name;
  final String subtitle;
  final bool attached;
  final VoidCallback? onTap;
  final Widget? trailing;
  final bool chevron;
  final bool showAddState;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 7, 6, 7),
        child: Row(
          children: [
            SizedBox(
              width: 28,
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, color: BColor.text),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: BColor.muted),
                  ),
                ],
              ),
            ),
            if (showAddState && !chevron)
              Padding(
                padding: EdgeInsets.only(left: 4, right: trailing == null ? 8 : 0),
                child: Icon(
                  attached ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                  size: 21,
                  color: attached ? BColor.green : BColor.dim,
                ),
              ),
            if (trailing != null)
              trailing!
            else if (chevron)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Icon(Icons.chevron_right_rounded, size: 20, color: BColor.muted),
              ),
          ],
        ),
      ),
    );
  }
}

class _SheetMessage extends StatelessWidget {
  const _SheetMessage({
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 30, color: BColor.muted),
          const SizedBox(height: 10),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: BColor.text, fontWeight: FontWeight.w500),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, height: 1.35, color: BColor.dim),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 12),
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}

class _NoStorageAccess extends StatelessWidget {
  const _NoStorageAccess();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline_rounded, size: 30, color: BColor.amber),
          const SizedBox(height: 10),
          const Text(
            'Attachments are off for this device',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: BColor.text),
          ),
          const SizedBox(height: 8),
          Text(
            'File access is a separate permission on the PC:\n'
            '• User files — upload from this phone and attach those files\n'
            '• Host files — browse folders on the PC and attach files from there\n\n'
            'On the PC open http://127.0.0.1:8787/admin, find this device and tick the permissions you need. They apply immediately.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, height: 1.4, color: BColor.dim),
          ),
        ],
      ),
    );
  }
}
