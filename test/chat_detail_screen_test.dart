import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/authentication/repositories/auth_repository.dart';
import 'package:postgram/features/disappearing_messages/models/disappearing_message_model.dart';
import 'package:postgram/features/disappearing_messages/repositories/disappearing_message_repository.dart';
import 'package:postgram/features/disappearing_messages/services/disappearing_message_service.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/features/messaging/screens/chat_detail_screen.dart';
import 'package:postgram/shared/models/message_model.dart';

void main() {
  testWidgets('composer reveals send and passes the selected recipient',
      (tester) async {
    final repository = _FakeChatRepository();
    await _pumpChat(tester, repository);

    expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Hello Bob');
    await tester.pump();

    expect(find.byIcon(Icons.send_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(repository.recipientUid, 'bob');
    expect(repository.message?.content, 'Hello Bob');
    expect(repository.message?.senderUid, 'alice');
    expect(repository.message?.type, MessageType.text);
    expect(find.byIcon(Icons.mic_none_rounded), findsOneWidget);
  });

  testWidgets('failed send keeps the draft and shows an error', (tester) async {
    final repository = _FakeChatRepository()
      ..sendError = StateError('permission-denied');
    await _pumpChat(tester, repository);

    await tester.enterText(find.byType(TextField), 'Keep this draft');
    await tester.pump();
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(
      find.text('Message could not be sent. Please try again.'),
      findsOneWidget,
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, 'Keep this draft');
    expect(find.byIcon(Icons.send_rounded), findsOneWidget);
  });
}

Future<void> _pumpChat(
  WidgetTester tester,
  _FakeChatRepository repository,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        chatRepositoryProvider.overrideWithValue(repository),
        authRepositoryProvider.overrideWithValue(
          AuthRepository(_FakeFirebaseAuth()),
        ),
        disappearingMessageServiceProvider.overrideWithValue(
          _FakeDisappearingMessageService(),
        ),
      ],
      child: const MaterialApp(
        home: ChatDetailScreen(
          conversationId: 'alice_bob',
          targetUid: 'bob',
          targetName: 'Bob',
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeChatRepository extends ChatRepository {
  String? recipientUid;
  MessageModel? message;
  Object? sendError;

  _FakeChatRepository() : super(_FakeFirestore());

  @override
  Stream<List<MessageModel>> streamMessages(String conversationId) {
    return Stream.value(const []);
  }

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamUser(String uid) {
    return const Stream.empty();
  }

  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamConversation(
    String conversationId,
  ) {
    return const Stream.empty();
  }

  @override
  Future<void> setTyping({
    required String conversationId,
    required String uid,
    required bool typing,
  }) async {}

  @override
  Future<void> markMessagesRead({
    required String conversationId,
    required String otherUid,
    required String uid,
  }) async {}

  @override
  Future<void> setMessagePinned({
    required String conversationId,
    required String messageId,
    required bool isPinned,
  }) async {}

  @override
  Future<void> sendMessage({
    required String conversationId,
    required String recipientUid,
    required MessageModel message,
    ChatMediaAttachment? media,
    DateTime? expiresAt,
    int? voiceNoteDurationSeconds,
  }) async {
    this.recipientUid = recipientUid;
    this.message = message;
    if (sendError != null) throw sendError!;
  }
}

class _FakeFirebaseAuth implements FirebaseAuth {
  @override
  User? get currentUser => const _FakeUser();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeUser implements User {
  const _FakeUser();

  @override
  String get uid => 'alice';

  @override
  String? get email => 'alice@example.com';

  @override
  String? get displayName => 'Alice';

  @override
  String? get photoURL => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeFirestore implements FirebaseFirestore {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeDisappearingMessageService extends DisappearingMessageService {
  _FakeDisappearingMessageService()
    : super(
        repository: DisappearingMessageRepository(
          firestore: _FakeFirestore(),
          auth: _FakeFirebaseAuth(),
        ),
      );

  @override
  Stream<ConversationDisappearingSettings> streamConversationSettings(
    String conversationId,
  ) =>
      Stream.value(
        ConversationDisappearingSettings.defaultSettings(conversationId),
      );
}
