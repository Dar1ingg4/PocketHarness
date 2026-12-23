import 'package:flutter/material.dart' hide Text;
import 'l10n_text.dart';

import '../api.dart';
import '../control_text.dart';
import '../models.dart';
import '../theme.dart';

/// Bottom sheet that mirrors Bionic's model picker dialog: search, model list
/// and the per-model Reasoning levels (scraped live from the Bionic UI).
class ModelSheet extends StatefulWidget {
  const ModelSheet({
    super.key,
    required this.client,
    required this.projectId,
    required this.sessionId,
    required this.currentModel,
    required this.currentReasoning,
    this.initial,
    this.onLoaded,
    this.onChanged,
  });

  final ApiClient client;
  final String projectId;
  final String sessionId;
  final String currentModel;
  final String currentReasoning;
  final ModelsResult? initial;
  final ValueChanged<ModelsResult>? onLoaded;
  final VoidCallback? onChanged;

  @override
  State<ModelSheet> createState() => _ModelSheetState();
}

class _ModelSheetState extends State<ModelSheet> {
  ModelsResult? _data;
  bool _loading = false;
  String? _error;
  String _query = '';
  late String _currentModel;
  late String _currentReasoning;
  String? _busyModel;
  String? _busyReasoning;

  bool get _busy => _busyModel != null || _busyReasoning != null;

  @override
  void initState() {
    super.initState();
    _currentModel = widget.currentModel;
    _currentReasoning = widget.currentReasoning;
    final cached = widget.initial;
    if (cached != null && cached.ok && cached.models.isNotEmpty) {
      _data = cached;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await widget.client
          .controlModels(projectId: widget.projectId, sessionId: widget.sessionId);
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (r.ok) {
          _data = r;
          // The picker is read from the active Bionic composer; ignore it when
          // Bionic switched to another session in the meantime.
          final same = r.composerSessionId.isEmpty || r.composerSessionId == widget.sessionId;
          if (same && r.composerModel.isNotEmpty) _currentModel = r.composerModel;
          if (same && r.reasoningCurrent.isNotEmpty) _currentReasoning = r.reasoningCurrent;
        } else {
          _error = controlErrorText(r.error, fallback: 'Could not load the model list');
        }
      });
      if (r.ok) widget.onLoaded?.call(r);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load the model list: $e';
      });
    }
  }

  Future<void> _selectModel(String name) async {
    if (_busy) return;
    setState(() {
      _busyModel = name;
      _error = null;
    });
    final r = await widget.client.controlPost('model', {
      'projectId': widget.projectId,
      'sessionId': widget.sessionId,
      'name': name,
    });
    if (!mounted) return;
    setState(() {
      _busyModel = null;
      if (r.ok) {
        if (r.model.isNotEmpty) _currentModel = r.model;
        if (r.reasoning.isNotEmpty) _currentReasoning = r.reasoning;
      } else {
        _error = controlErrorText(r.error, fallback: 'Could not switch the model');
      }
    });
    if (r.ok) widget.onChanged?.call();
  }

  Future<void> _selectReasoning(String level) async {
    if (_busy) return;
    setState(() {
      _busyReasoning = level;
      _error = null;
    });
    final r = await widget.client.controlPost('reasoning', {
      'projectId': widget.projectId,
      'sessionId': widget.sessionId,
      'level': level,
    });
    if (!mounted) return;
    setState(() {
      _busyReasoning = null;
      if (r.ok) {
        _currentReasoning = r.reasoning.isNotEmpty ? r.reasoning : level;
        if (r.model.isNotEmpty) _currentModel = r.model;
      } else {
        _error = controlErrorText(r.error, fallback: 'Could not change reasoning');
      }
    });
    if (r.ok) widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    final levels = data?.reasoningLevels ?? const <String>[];
    final q = _query.trim().toLowerCase();
    final models = (data?.models ?? const <ModelOption>[])
        .where((m) => q.isEmpty || m.name.toLowerCase().contains(q))
        .toList();

    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.72,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 8, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text('Model', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: BColor.text)),
                  ),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                  IconButton(
                    tooltip: tr(context, 'Refresh models'),
                    icon: const Icon(Icons.refresh_rounded),
                    onPressed: _loading || _busy ? null : _load,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                style: const TextStyle(fontSize: 14.5, color: BColor.text),
                decoration: InputDecoration(
                  hintText: tr(context, 'Filter models'),
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  prefixIconConstraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
            if (levels.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'REASONING',
                      style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.8, color: BColor.muted),
                    ),
                    const SizedBox(height: 7),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final lv in levels)
                          _LevelChip(
                            label: lv,
                            selected: lv.toLowerCase() == _currentReasoning.toLowerCase(),
                            busy: _busyReasoning == lv,
                            onTap: () => _selectReasoning(lv),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            if (_error != null)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: BColor.redSoft,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: BColor.red.withValues(alpha: 0.4)),
                ),
                child: Text(_error!, style: const TextStyle(fontSize: 12.5, height: 1.35, color: Color(0xFFFFB4B6))),
              ),
            const Divider(height: 1),
            Expanded(child: _buildList(models)),
          ],
        ),
      ),
    );
  }

  Widget _buildList(List<ModelOption> models) {
    if (_data == null) {
      return Center(
        child: _loading
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  _error ?? 'No model list available',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: BColor.dim),
                ),
              ),
      );
    }
    if (models.isEmpty) {
      return const Center(
        child: Text('No models match', style: TextStyle(fontSize: 13.5, color: BColor.muted)),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      itemCount: models.length,
      separatorBuilder: (_, _) => const Divider(height: 1, indent: 52),
      itemBuilder: (context, i) {
        final m = models[i];
        final selected = m.name.toLowerCase() == _currentModel.toLowerCase();
        final busy = _busyModel == m.name;
        return InkWell(
          onTap: _busy ? null : () => _selectModel(m.name),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 13, 16, 13),
            child: Row(
              children: [
                Icon(
                  Icons.cloud_outlined,
                  size: 18,
                  color: selected ? BColor.accent : BColor.dim,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    m.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? BColor.text : BColor.dim,
                    ),
                  ),
                ),
                if (busy)
                  const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                else if (selected)
                  const Icon(Icons.check_rounded, size: 18, color: BColor.accent),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LevelChip extends StatelessWidget {
  const _LevelChip({required this.label, required this.selected, required this.busy, required this.onTap});

  final String label;
  final bool selected;
  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? BColor.accentSoft : BColor.panelHi,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: busy ? null : onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? BColor.accent.withValues(alpha: 0.7) : BColor.borderHi),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (busy)
                const Padding(
                  padding: EdgeInsets.only(right: 6),
                  child: SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else if (selected)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(Icons.check_rounded, size: 14, color: BColor.accent),
                ),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? BColor.text : BColor.dim,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
