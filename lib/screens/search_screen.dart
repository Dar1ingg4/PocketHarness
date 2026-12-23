import 'dart:async';

import 'package:flutter/material.dart' hide Text;
import '../widgets/l10n_text.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';

/// Full-text search across all chats on the PC (`GET /api/search?q=`).
/// Returns the chosen [SearchResult] to the caller, or null.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.client});

  final ApiClient client;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  Timer? _debounce;
  String _query = '';
  bool _loading = false;
  bool _unsupported = false;
  String? _error;
  List<SearchResult> _results = const [];

  @override
  void initState() {
    super.initState();
    _focus.requestFocus();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    _debounce?.cancel();
    final q = v.trim();
    if (q.length < 2) {
      setState(() {
        _query = q;
        _loading = false;
        _error = null;
        _unsupported = false;
        _results = const [];
      });
      return;
    }
    setState(() => _query = q);
    _debounce = Timer(const Duration(milliseconds: 350), () => _run(q));
  }

  Future<void> _run(String q) async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await widget.client.search(q);
      if (!mounted || _query != q) return;
      setState(() {
        _loading = false;
        _unsupported = !res.supported;
        _results = res.results;
      });
    } catch (e) {
      if (!mounted || _query != q) return;
      setState(() {
        _loading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _query;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 60,
        titleSpacing: 0,
        title: TextField(
          key: const ValueKey('search-field'),
          controller: _controller,
          focusNode: _focus,
          textInputAction: TextInputAction.search,
          onChanged: _onChanged,
          onSubmitted: (v) {
            final t = v.trim();
            if (t.length >= 2) _run(t);
          },
          style: TextStyle(fontSize: 15.5, color: BColor.text),
          decoration: InputDecoration(
            hintText: tr(context, 'Search all chats'),
            hintStyle: TextStyle(fontSize: 15.5, color: BColor.muted),
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            prefixIcon: Icon(Icons.search_rounded, size: 20, color: BColor.dim),
            prefixIconConstraints: const BoxConstraints(minWidth: 38),
          ),
        ),
        actions: [
          if (_controller.text.isNotEmpty)
            IconButton(
              tooltip: tr(context, 'Clear'),
              icon: const Icon(Icons.close_rounded, size: 20),
              onPressed: () {
                _controller.clear();
                _onChanged('');
                _focus.requestFocus();
              },
            ),
        ],
      ),
      body: _buildBody(q),
    );
  }

  Widget _buildBody(String q) {
    if (q.length < 2) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.manage_search_rounded, size: 38, color: BColor.muted),
              const SizedBox(height: 12),
              Text(
                'Type at least 2 characters to search messages, titles and tool output in every chat.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13.5, height: 1.45, color: BColor.dim),
              ),
            ],
          ),
        ),
      );
    }
    if (_loading && _results.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.cloud_off_rounded, size: 34, color: BColor.muted),
              const SizedBox(height: 12),
              Text(_error!, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: BColor.dim)),
              const SizedBox(height: 14),
              OutlinedButton(onPressed: () => _run(q), child: const Text('Retry')),
            ],
          ),
        ),
      );
    }
    if (_unsupported) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(
            'This PC gateway is too old for full-text search. Update PocketHarness on the PC.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.45, color: BColor.dim),
          ),
        ),
      );
    }
    if (_results.isEmpty) {
      return Center(
        child: Text(
          'No chats match “$q”',
          style: TextStyle(fontSize: 13.5, color: BColor.dim),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: _results.length + 1,
      separatorBuilder: (_, _) => Divider(height: 1, color: BColor.border),
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
            child: Row(
              children: [
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.only(right: 8),
                    child: SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                Text(
                  '${_results.length} ${_results.length == 1 ? 'result' : 'results'}',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: BColor.muted),
                ),
              ],
            ),
          );
        }
        final r = _results[i - 1];
        return InkWell(
          key: ValueKey('search-result-${r.projectId}-${r.sessionId}'),
          onTap: () => Navigator.of(context).pop(r),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        r.title.isEmpty ? 'New chat' : r.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: BColor.text),
                      ),
                    ),
                    if (r.ts > 0) ...[
                      const SizedBox(width: 8),
                      Text(formatAgo(r.ts), style: TextStyle(fontSize: 11.5, color: BColor.muted)),
                    ],
                  ],
                ),
                if (r.projectName.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      r.projectName,
                      style: TextStyle(fontSize: 11.5, color: BColor.muted),
                    ),
                  ),
                if (r.snippet.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: _Snippet(text: r.snippet, query: q),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Snippet with the matched words highlighted.
class _Snippet extends StatelessWidget {
  const _Snippet({required this.text, required this.query});

  final String text;
  final String query;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(fontSize: 12.8, height: 1.4, color: BColor.dim);
    final hit = base.copyWith(color: BColor.text, fontWeight: FontWeight.w600);
    final needle = query.trim().toLowerCase();
    final spans = <TextSpan>[];
    if (needle.isEmpty) {
      spans.add(TextSpan(text: text, style: base));
    } else {
      final lower = text.toLowerCase();
      var start = 0;
      while (true) {
        final i = lower.indexOf(needle, start);
        if (i < 0) {
          if (start < text.length) spans.add(TextSpan(text: text.substring(start), style: base));
          break;
        }
        if (i > start) spans.add(TextSpan(text: text.substring(start, i), style: base));
        spans.add(TextSpan(text: text.substring(i, i + needle.length), style: hit));
        start = i + needle.length;
      }
    }
    return Text.rich(
      TextSpan(children: spans),
      maxLines: 3,
      overflow: TextOverflow.ellipsis,
    );
  }
}
