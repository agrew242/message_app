// Reactions, Messenger-style: long-press a message for a row of quick
// reactions, any other emoji, or a GIF in reply. Reactions show as a small
// bubble under the message; tap it to see who reacted.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../format.dart';
import '../models.dart';
import '../widgets.dart';
import 'gif_picker.dart';

sealed class _Action {}

class _React extends _Action {
  _React(this.emoji);
  final String emoji;
}

class _MoreEmoji extends _Action {}

class _ReplyWithGif extends _Action {}

class _Copy extends _Action {}

/// The long-press menu for a message.
Future<void> showMessageActions(BuildContext context, ChatMessage message) async {
  final state = AppScope.read(context);
  final me = state.me!.username;
  String? mine;
  for (final r in message.reactions) {
    if (r.by == me) mine = r.emoji;
  }
  final action = await showModalBottomSheet<_Action>(
    context: context,
    showDragHandle: true,
    builder: (_) => _ActionsSheet(message: message, mine: mine, gifs: state.gifsEnabled),
  );
  if (action == null || !context.mounted) return;
  try {
    switch (action) {
      case _React(:final emoji):
        // Tapping your own reaction again takes it back.
        await state.react(message.chatId, message.id, emoji == mine ? null : emoji);
      case _MoreEmoji():
        final emoji = await showEmojiPicker(context);
        if (emoji != null) await state.react(message.chatId, message.id, emoji == mine ? null : emoji);
      case _ReplyWithGif():
        final gif = await showGifPicker(context);
        if (gif != null) await state.sendGif(message.chatId, gif, replyTo: message.id);
      case _Copy():
        await Clipboard.setData(ClipboardData(text: message.body));
        if (context.mounted) showInfo(context, 'Copied');
    }
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}

class _ActionsSheet extends StatelessWidget {
  const _ActionsSheet({required this.message, required this.mine, required this.gifs});

  final ChatMessage message;

  /// Our current reaction, if any.
  final String? mine;
  final bool gifs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mine = this.mine;
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            separatorTime(context, message.time),
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                for (final emoji in quickReactions)
                  IconButton(
                    tooltip: emoji == mine ? 'Take back $emoji' : 'React with $emoji',
                    style: IconButton.styleFrom(
                      backgroundColor: emoji == mine ? theme.colorScheme.primaryContainer : null,
                    ),
                    icon: Text(emoji, style: const TextStyle(fontSize: 26)),
                    onPressed: () => Navigator.pop(context, _React(emoji)),
                  ),
                IconButton(
                  tooltip: 'More emoji',
                  icon: const Icon(Icons.add_reaction_outlined),
                  onPressed: () => Navigator.pop(context, _MoreEmoji()),
                ),
              ],
            ),
          ),
          if (mine != null && !quickReactions.contains(mine))
            ListTile(
              leading: Text(mine, style: const TextStyle(fontSize: 24)),
              title: Text('Take back your $mine'),
              onTap: () => Navigator.pop(context, _React(mine)),
            ),
          if (gifs)
            ListTile(
              leading: const Icon(Icons.gif_box_outlined),
              title: const Text('React with a GIF or meme'),
              onTap: () => Navigator.pop(context, _ReplyWithGif()),
            ),
          if (message.body.isNotEmpty)
            ListTile(
              leading: const Icon(Icons.copy_outlined),
              title: const Text('Copy text'),
              onTap: () => Navigator.pop(context, _Copy()),
            ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Every emoji on offer. Resolves to the one picked, or null.
Future<String?> showEmojiPicker(BuildContext context) => showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return FractionallySizedBox(
          heightFactor: 0.7,
          child: CustomScrollView(
            slivers: [
              for (final (title, emojis) in emojiGroups) ...[
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: Text(title, style: theme.textTheme.titleSmall),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 48),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: () => Navigator.pop(sheetContext, emojis[i]),
                        child: Center(child: Text(emojis[i], style: const TextStyle(fontSize: 26))),
                      ),
                      childCount: emojis.length,
                    ),
                  ),
                ),
              ],
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
          ),
        );
      },
    );

/// Who reacted with what. Tapping your own takes it back.
Future<void> showReactions(BuildContext context, ChatMessage message) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) {
        final state = AppScope.of(sheetContext);
        final me = state.me!.username;
        // Follow changes while the sheet is open.
        var current = message;
        for (final m in state.historyOf(message.chatId) ?? const <ChatMessage>[]) {
          if (m.id == message.id) current = m;
        }
        final theme = Theme.of(sheetContext);
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text('Reactions', style: theme.textTheme.titleMedium),
              ),
              if (current.reactions.isEmpty)
                const ListTile(title: Text('No reactions any more')),
              for (final r in current.reactions)
                ListTile(
                  leading: Avatar(name: state.nameOf(r.by), seed: r.by),
                  title: Text(r.by == me ? 'You' : state.nameOf(r.by)),
                  subtitle: r.by == me ? const Text('Tap to take it back') : null,
                  trailing: Text(r.emoji, style: const TextStyle(fontSize: 24)),
                  onTap: r.by != me
                      ? null
                      : () async {
                          Navigator.pop(sheetContext);
                          try {
                            await state.react(message.chatId, message.id, null);
                          } catch (e) {
                            if (context.mounted) showError(context, e);
                          }
                        },
                ),
            ],
          ),
        );
      },
    );

/// The small bubble of reactions under a message.
class ReactionPill extends StatelessWidget {
  const ReactionPill({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final counts = reactionCounts(message.reactions);
    final total = message.reactions.length;
    final emojis = counts.take(3).map((c) => c.$1).join();
    return Semantics(
      container: true,
      button: true,
      label: '${total == 1 ? '1 reaction' : '$total reactions'}: ${counts.map((c) => c.$1).join(' ')}',
      excludeSemantics: true,
      child: Material(
        color: theme.colorScheme.surface,
        elevation: 1,
        shape: StadiumBorder(side: BorderSide(color: theme.colorScheme.outlineVariant)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => showReactions(context, message),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text(
              total > 1 ? '$emojis $total' : emojis,
              style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurface),
            ),
          ),
        ),
      ),
    );
  }
}

/// "Alex replied to you", and what they replied to, above a reply.
class ReplyQuote extends StatelessWidget {
  const ReplyQuote({super.key, required this.reply, required this.target, required this.maxWidth});

  final ChatMessage reply;

  /// What it answers, if it's still in this chat's history.
  final ChatMessage? target;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final theme = Theme.of(context);
    final me = state.me!.username;
    final target = this.target;
    final who = reply.outgoing ? 'You' : state.nameOf(reply.senderUsername);
    final String whom;
    if (target == null) {
      whom = 'a message';
    } else if (target.senderUsername == me) {
      whom = reply.outgoing ? 'yourself' : 'you';
    } else {
      whom = state.nameOf(target.senderUsername);
    }
    final grey = theme.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: reply.outgoing ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.reply, size: 14, color: grey),
            const SizedBox(width: 4),
            Text('$who replied to $whom', style: theme.textTheme.bodySmall?.copyWith(color: grey)),
          ],
        ),
        if (target != null)
          Container(
            margin: const EdgeInsets.only(top: 2, bottom: 2),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            constraints: BoxConstraints(maxWidth: maxWidth),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              snippet(target),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: grey),
            ),
          ),
      ],
    );
  }
}
