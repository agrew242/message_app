// GIF and meme search, from KLIPY.
//
// Searches go straight from this phone to KLIPY. What's picked is sent as
// KLIPY's link, and every phone in the chat loads it from KLIPY: their terms
// don't allow copying it anywhere else. The app only ever loads links on
// KLIPY's own servers (see isGifUrl).

import 'dart:async';

import 'package:flutter/material.dart';

import '../app.dart';
import '../backend.dart';
import '../models.dart';

/// Opens GIF and meme search. Resolves to what was picked, or null.
Future<Gif?> showGifPicker(BuildContext context) => showModalBottomSheet<Gif>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const FractionallySizedBox(heightFactor: 0.9, child: GifPicker()),
    );

class GifPicker extends StatefulWidget {
  const GifPicker({super.key});

  @override
  State<GifPicker> createState() => _GifPickerState();
}

class _GifPickerState extends State<GifPicker> {
  final _query = TextEditingController();
  final _items = <GifItem>[];
  Timer? _debounce;
  GifKind _kind = GifKind.gifs;
  int? _next = 1;
  bool _loading = true;
  String? _error;

  /// Bumped by every new search, so answers to older ones are dropped.
  int _search = 0;

  @override
  void initState() {
    super.initState();
    // Trending, once the sheet is up.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load(fresh: true);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _queryChanged(String _) {
    _debounce?.cancel();
    // Wait for a pause in typing: every search counts against KLIPY's limit.
    _debounce = Timer(const Duration(milliseconds: 500), () => _load(fresh: true));
  }

  Future<void> _load({bool fresh = false}) async {
    final page = fresh ? 1 : _next;
    if (page == null || (_loading && !fresh && _items.isNotEmpty)) return;
    final search = fresh ? ++_search : _search;
    final state = AppScope.read(context);
    setState(() {
      _loading = true;
      _error = null;
      if (fresh) {
        _items.clear();
        _next = 1;
      }
    });
    try {
      final result = await state.searchGifs(_kind, _query.text, page);
      if (!mounted || search != _search) return;
      setState(() {
        _items.addAll(result.items);
        _next = result.next;
      });
    } on BackendException catch (e) {
      if (mounted && search == _search) setState(() => _error = e.message);
    } catch (e) {
      if (mounted && search == _search) setState(() => _error = 'Something went wrong: $e');
    } finally {
      if (mounted && search == _search) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<GifKind>(
            segments: const [
              ButtonSegment(value: GifKind.gifs, label: Text('GIFs')),
              ButtonSegment(value: GifKind.memes, label: Text('Memes')),
            ],
            selected: {_kind},
            showSelectedIcon: false,
            onSelectionChanged: (selected) {
              setState(() => _kind = selected.first);
              _load(fresh: true);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            controller: _query,
            onChanged: _queryChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) {
              _debounce?.cancel();
              _load(fresh: true);
            },
            decoration: InputDecoration(
              // KLIPY asks for exactly this placeholder.
              hintText: 'Search KLIPY',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              filled: true,
              fillColor: theme.colorScheme.surfaceContainerHighest,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(child: _results()),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Text(
            'Powered by KLIPY. KLIPY sees what you search, and everyone in the chat loads the GIFs you send from '
            'KLIPY. Your messages stay private.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }

  Widget _results() {
    if (_items.isEmpty) {
      if (_loading) return const Center(child: CircularProgressIndicator());
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error ?? 'Nothing found. Try another word.', textAlign: TextAlign.center),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 180,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
      ),
      itemCount: _items.length + (_next != null ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == _items.length) {
          return Center(
            child: _loading
                ? const CircularProgressIndicator()
                : TextButton(onPressed: _load, child: Text(_error == null ? 'More' : 'Try again')),
          );
        }
        final item = _items[i];
        return Semantics(
          button: true,
          label: item.title.isEmpty ? 'GIF' : item.title,
          excludeSemantics: true,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => Navigator.pop(context, item.send),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: GifImage(gif: item.preview),
            ),
          ),
        );
      },
    );
  }
}

/// A GIF from KLIPY's servers, straight from KLIPY's URL. Anything not on
/// those servers is never loaded.
class GifImage extends StatelessWidget {
  const GifImage({super.key, required this.gif, this.fit = BoxFit.cover});

  final Gif gif;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final broken = ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: Center(child: Icon(Icons.broken_image_outlined, color: scheme.onSurfaceVariant)),
    );
    if (!gif.safe) return broken;
    return Image.network(
      gif.url,
      fit: fit,
      excludeFromSemantics: true,
      // If KLIPY's server doesn't let the app read the image, the browser
      // shows it as an ordinary web image instead.
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : ColoredBox(color: scheme.surfaceContainerHighest),
      errorBuilder: (context, error, stack) => broken,
    );
  }
}
