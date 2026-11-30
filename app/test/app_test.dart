// Screen-level tests against an in-memory fake of the encryption core.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:messenger/app.dart';
import 'package:messenger/backend.dart';
import 'package:messenger/models.dart';

const _bob = 'bob/b0b';
const _alice = 'alice/a11ce';

ChatMessage _msg(
  String id,
  String text, {
  bool outgoing = false,
  int minutesAgo = 5,
  Map<String, dynamic>? notice,
  Gif? gif,
  String? replyTo,
}) {
  return ChatMessage.fromJson({
    'id': id,
    'chat_id': 'c1',
    'sender': outgoing ? _alice : _bob,
    'body': text,
    'sent_at_ms': DateTime.now().subtract(Duration(minutes: minutesAgo)).millisecondsSinceEpoch,
    'outgoing': outgoing,
    'delivered_to': outgoing ? [_bob] : <String>[],
    'read_by': <String>[],
    'read': outgoing,
    if (notice != null) 'notice': notice,
    if (gif != null) 'gif': gif.toJson(),
    if (replyTo != null) 'reply_to': replyTo,
  });
}

/// The same message with other reactions.
ChatMessage _withReactions(ChatMessage m, List<Reaction> reactions) => ChatMessage(
      id: m.id,
      chatId: m.chatId,
      sender: m.sender,
      body: m.body,
      attachment: m.attachment,
      sentAtMs: m.sentAtMs,
      outgoing: m.outgoing,
      deliveredTo: m.deliveredTo,
      readBy: m.readBy,
      read: m.read,
      notice: m.notice,
      gif: m.gif,
      replyTo: m.replyTo,
      reactions: reactions,
    );

class FakeBackend implements Backend {
  FakeBackend({this.state = 'ready', this.pin});

  String state;
  final String? pin;
  void Function(LiveUpdate update)? listener;
  final calls = <String>[];
  final messages = <ChatMessage>[];
  bool registered = false;
  int unread = 0;

  void emit(LiveUpdate update) => listener?.call(update);

  @override
  Future<StartInfo> start() async => StartInfo(
      state: state, relay: 'https://relay.test', ios: false, standalone: false, pushSupported: true, gifs: true);

  @override
  Future<void> register({required String relay, required String invite, required String username}) async {
    calls.add('register $username $invite $relay');
    registered = true;
  }

  @override
  Future<void> unlock(String pin) async {
    if (pin != this.pin) throw BackendException('WrongPin', "That PIN isn't right");
  }

  @override
  void listen(void Function(LiveUpdate update) onUpdate) => listener = onUpdate;

  @override
  Future<Me> whoami() async => Me(
        username: 'alice',
        identity: _alice,
        displayName: 'Alice',
        verificationCode: 'msgr1:alice:AAAA',
        relayUrl: 'https://relay.test',
        readReceipts: true,
      );

  @override
  Future<List<ChatSummary>> chatList() async => messages.isEmpty
      ? []
      : [
          ChatSummary(
            chatId: 'c1',
            active: true,
            members: [_alice, _bob],
            title: 'Bobby',
            last: messages.last,
            unread: unread,
          ),
        ];

  @override
  Future<List<ChatMessage>> history(String chatId) async => List.of(messages);

  @override
  Future<List<String>> members(String chatId) async => [_alice, _bob];

  @override
  Future<List<Contact>> contacts() async => [Contact(username: 'bob', verified: false, displayName: 'Bobby')];

  @override
  Future<String> safetyNumber(String username) async => List.filled(12, '12345').join(' ');

  @override
  Future<String> invite() async => 'INVITE-123';

  @override
  Future<String> createChat(List<String> usernames) async => 'c1';

  @override
  Future<void> addMembers(String chatId, List<String> usernames) async {}

  @override
  Future<void> removeMembers(String chatId, List<String> usernames) async {}

  @override
  Future<void> removeDevices(String chatId, List<String> deviceIds) async {}

  @override
  Future<void> rotateKeys(String chatId) async {}

  @override
  Future<void> forgetChat(String chatId) async => messages.clear();

  @override
  Future<ChatMessage> sendText(String chatId, String text) async {
    calls.add('send $text');
    final m = _msg('m${messages.length}', text, outgoing: true, minutesAgo: 0);
    messages.add(m);
    return m;
  }

  @override
  Future<void> react(String chatId, String messageId, String? emoji) async {
    calls.add('react $messageId ${emoji ?? '-'}');
    final i = messages.indexWhere((m) => m.id == messageId);
    final m = messages[i];
    messages[i] = _withReactions(m, [
      ...m.reactions.where((r) => r.by != 'alice'),
      if (emoji != null) Reaction(by: 'alice', emoji: emoji),
    ]);
  }

  @override
  Future<ChatMessage> sendGif(String chatId, Gif gif, {String? replyTo}) async {
    calls.add('gif ${gif.url}${replyTo == null ? '' : ' reply $replyTo'}');
    final m = _msg('g${messages.length}', '', outgoing: true, minutesAgo: 0, gif: gif, replyTo: replyTo);
    messages.add(m);
    return m;
  }

  @override
  Future<GifPage> searchGifs(GifKind kind, String query, int page) async {
    calls.add('search ${kind.name} $query $page');
    Gif rendition(String size) =>
        Gif(url: 'https://static.klipy.com/ii/t/parrot-$size.webp', width: 200, height: 150, title: 'Party parrot');
    return GifPage(
      items: [GifItem(id: 'parrot', title: 'Party parrot', preview: rendition('sm'), send: rendition('md'))],
      next: null,
    );
  }

  @override
  Future<ChatMessage?> sendPhoto(String chatId) async => null;

  @override
  Future<String> photoUrl(Attachment attachment) => Completer<String>().future;

  @override
  Future<void> markRead(String chatId) async {
    calls.add('read $chatId');
    unread = 0;
  }

  @override
  void sendTyping(String chatId) => calls.add('typing');

  @override
  void syncNow() {}

  @override
  Future<void> setDisplayName(String name) async => calls.add('name $name');

  @override
  Future<void> setReadReceipts(bool on) async {}

  @override
  Future<VerifyResult> verifyCode(String code) async => VerifyResult.verified;

  @override
  Future<void> markVerified(String username) async {}

  @override
  Future<void> resetVerification(String username) async {}

  @override
  Future<String?> scanQr() async => null;

  @override
  Future<PushStatus> pushStatus() async =>
      PushStatus(supported: true, permission: 'default', standalone: false, ios: false);

  @override
  Future<void> enablePush() async {}

  @override
  Future<bool> hasPin() async => pin != null;

  @override
  Future<void> setPin(String? pin) async {}

  @override
  Future<String> share(String text) async => 'copied';

  @override
  void setBadge(int count) {}

  @override
  Future<void> wipe() async {}
}

/// An iPhone-sized screen (390 x 844 points).
void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('signing up lands on an empty chat list', (tester) async {
    _phone(tester);
    final backend = FakeBackend(state: 'new');
    await tester.pumpWidget(MessengerApp(backend: backend));
    await tester.pumpAndSettle();
    expect(find.text('Welcome to Messenger'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Your name'), 'Alice');
    await tester.enterText(find.widgetWithText(TextField, 'Username'), 'Alice');
    await tester.enterText(find.widgetWithText(TextField, 'Invite code'), ' CODE1 ');
    await _tap(tester, find.text('Create account'));

    expect(backend.calls, contains('register alice CODE1 https://relay.test'));
    expect(backend.calls, contains('name Alice'));
    expect(find.text('No chats yet'), findsOneWidget);
  });

  testWidgets('bad usernames are caught before anything is sent', (tester) async {
    _phone(tester);
    final backend = FakeBackend(state: 'new');
    await tester.pumpWidget(MessengerApp(backend: backend));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Username'), 'no spaces allowed');
    await tester.enterText(find.widgetWithText(TextField, 'Invite code'), 'CODE1');
    await _tap(tester, find.text('Create account'));
    expect(find.textContaining('Usernames are 3 to 32'), findsOneWidget);
    expect(backend.registered, isFalse);
  });

  testWidgets('a wrong PIN is refused and the right one unlocks', (tester) async {
    _phone(tester);
    final backend = FakeBackend(state: 'locked', pin: '123456');
    await tester.pumpWidget(MessengerApp(backend: backend));
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '000000');
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text("That PIN isn't right."), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Chats'), findsOneWidget);
  });

  testWidgets('chats show previews, open, mark read and send', (tester) async {
    _phone(tester);
    final backend = FakeBackend()
      ..messages.addAll([
        _msg('n0', '', minutesAgo: 30, notice: {'type': 'joined', 'members': [_alice, _bob]}),
        _msg('m0', 'hi alice', minutesAgo: 10),
      ])
      ..unread = 1;
    await tester.pumpWidget(MessengerApp(backend: backend));
    await tester.pumpAndSettle();

    expect(find.text('Bobby'), findsOneWidget);
    expect(find.text('hi alice'), findsOneWidget);
    expect(find.text('1'), findsOneWidget); // unread badge

    await tester.tap(find.text('Bobby'));
    await tester.pumpAndSettle();
    expect(backend.calls, contains('read c1'));
    expect(find.text('Bobby added you'), findsOneWidget);
    expect(find.text('hi alice'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Message'), 'hey bob');
    await tester.pump(); // the Send button wakes up once there's text
    expect(backend.calls, contains('typing'));
    await _tap(tester, find.byTooltip('Send'));
    expect(backend.calls, contains('send hey bob'));
    expect(find.text('hey bob'), findsOneWidget);
    expect(find.text('Delivered'), findsOneWidget);

    // Bob starts typing.
    backend.emit(TypingUpdate('c1', _bob));
    await tester.pump();
    expect(find.text('typing…'), findsOneWidget);
    expect(find.text('•••'), findsOneWidget);
  });

  testWidgets('long-press a message to react; tap the reactions to see who', (tester) async {
    _phone(tester);
    final backend = FakeBackend()..messages.add(_msg('m0', 'pizza friday?'));
    await tester.pumpWidget(MessengerApp(backend: backend));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Bobby'));

    await tester.longPress(find.text('pizza friday?'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('More emoji'), findsOneWidget);
    await _tap(tester, find.byTooltip('React with ❤️'));
    expect(backend.calls, contains('react m0 ❤️'));
    expect(find.text('❤️'), findsOneWidget);

    // Choosing it again takes it back; another emoji replaces it.
    await tester.longPress(find.text('pizza friday?'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Take back ❤️'), findsOneWidget);
    await _tap(tester, find.byTooltip('React with 😆'));
    expect(backend.calls, contains('react m0 😆'));
    expect(find.text('😆'), findsOneWidget);
    expect(find.text('❤️'), findsNothing);

    // Who reacted, and taking it back from there.
    await _tap(tester, find.text('😆'));
    expect(find.text('Reactions'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    await _tap(tester, find.text('Tap to take it back'));
    expect(backend.calls, contains('react m0 -'));
    expect(find.text('😆'), findsNothing);
  });

  testWidgets('GIFs: search KLIPY, send one, or answer a message with one', (tester) async {
    _phone(tester);
    final backend = FakeBackend()..messages.add(_msg('m0', 'pizza friday?'));
    await tester.pumpWidget(MessengerApp(backend: backend));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Bobby'));

    await _tap(tester, find.byTooltip('GIFs and memes'));
    expect(find.text('Search KLIPY'), findsOneWidget);
    expect(backend.calls, contains('search gifs  1'));
    await _tap(tester, find.bySemanticsLabel('Party parrot'));
    expect(backend.calls, contains('gif https://static.klipy.com/ii/t/parrot-md.webp'));
    expect(find.bySemanticsLabel('Party parrot'), findsOneWidget);

    // Memes are one tap away.
    await _tap(tester, find.byTooltip('GIFs and memes'));
    await _tap(tester, find.text('Memes'));
    expect(backend.calls, contains('search memes  1'));
    await tester.enterText(find.widgetWithText(TextField, 'Search KLIPY'), 'mondays');
    await tester.pump(const Duration(milliseconds: 600)); // the pause before searching
    await tester.pumpAndSettle();
    expect(backend.calls, contains('search memes mondays 1'));
    await tester.tapAt(const Offset(20, 20)); // closes the sheet without sending
    await tester.pumpAndSettle();

    // From the long-press menu, as an answer to that message.
    await tester.longPress(find.text('pizza friday?'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('React with a GIF or meme'));
    // The picker's result, on top of the GIF already in the chat.
    await _tap(tester, find.bySemanticsLabel('Party parrot').last);
    expect(backend.calls, contains('gif https://static.klipy.com/ii/t/parrot-md.webp reply m0'));
    expect(find.text('You replied to Bobby'), findsOneWidget);
  });

  testWidgets('a changed security code is announced', (tester) async {
    _phone(tester);
    final backend = FakeBackend()..messages.add(_msg('m0', 'hello'));
    await tester.pumpWidget(MessengerApp(backend: backend));
    await tester.pumpAndSettle();
    backend.emit(EventsUpdate([
      {'type': 'identity_changed', 'chat_id': 'c1', 'username': 'bob', 'was_verified': true},
    ]));
    await tester.pumpAndSettle();
    expect(find.textContaining("Bobby's security code changed"), findsOneWidget);
  });

  testWidgets('the verify screen shows a code and the safety number', (tester) async {
    _phone(tester);
    final backend = FakeBackend()..messages.add(_msg('m0', 'hello'));
    await tester.pumpWidget(MessengerApp(backend: backend));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Bobby'));
    await _tap(tester, find.byTooltip('Chat details'));
    await _tap(tester, find.text('@bob · not verified'));
    expect(find.text('Verify Bobby'), findsOneWidget);
    final matchButton = find.text('We compared: the numbers match');
    await tester.scrollUntilVisible(matchButton, 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('12345  12345  12345  12345'), findsOneWidget);
    expect(matchButton, findsOneWidget);
  });
}
