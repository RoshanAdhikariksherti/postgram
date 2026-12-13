import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:postgram/features/messaging/repositories/chat_repository.dart';
import 'package:postgram/shared/models/message_model.dart';

void main() {
  group('ChatRepository.sendMessage', () {
    test(
      'first message atomically writes parent then message with auth sender',
      () async {
        final firestore = _RecordingFirestore();
        final repository = _repository(firestore);

        await repository.sendMessage(
          conversationId: 'alice_bob',
          recipientUid: 'bob',
          message: _message(senderUid: 'mallory'),
        );

        expect(firestore.events, [
          'batch',
          'set:conversations/alice_bob',
          'set:conversations/alice_bob/messages/message-1',
          'commit',
        ]);
        expect(firestore.mergePaths, {'conversations/alice_bob'});

        final conversation = firestore.writes['conversations/alice_bob']!;
        expect(conversation['id'], 'alice_bob');
        expect(conversation['type'], 'direct');
        expect(conversation['participants'], ['alice', 'bob']);
        expect(conversation['lastMessage'], 'Hello Bob');
        expect(conversation['lastMessageSenderUid'], 'alice');
        expect(conversation['updatedAt'], isA<FieldValue>());

        final message =
            firestore.writes['conversations/alice_bob/messages/message-1']!;
        expect(message['id'], 'message-1');
        expect(message['conversationId'], 'alice_bob');
        expect(message['senderUid'], 'alice');
        expect(message['senderUsername'], 'alice@example.com'.split('@').first);
        expect(message['senderDisplayName'], 'Alice Example');
        expect(message['senderPhotoUrl'], 'https://example.com/alice.jpg');
        expect(message['readByUids'], ['alice']);
        expect(message['type'], 'text');
        expect(DateTime.tryParse(message['createdAt'] as String), isNotNull);
      },
    );

    test(
      'stores participants canonically when the sender UID sorts second',
      () async {
        final firestore = _RecordingFirestore();
        final repository = _repository(
          firestore,
          user: const _FakeUser(uid: 'zed'),
        );

        await repository.sendMessage(
          conversationId: 'bob_zed',
          recipientUid: 'bob',
          message: _message(conversationId: 'bob_zed'),
        );

        expect(firestore.writes['conversations/bob_zed']!['participants'], [
          'bob',
          'zed',
        ]);
      },
    );

    test('rejects a recipient that does not match the conversation', () async {
      final firestore = _RecordingFirestore();
      final repository = _repository(firestore);

      await expectLater(
        repository.sendMessage(
          conversationId: 'alice_bob',
          recipientUid: 'mallory',
          message: _message(),
        ),
        throwsArgumentError,
      );

      expect(firestore.events, isEmpty);
    });

    test('rejects sending while signed out without writing', () async {
      final firestore = _RecordingFirestore();
      final repository = _repository(firestore, user: null);

      await expectLater(
        repository.sendMessage(
          conversationId: 'alice_bob',
          recipientUid: 'bob',
          message: _message(),
        ),
        throwsStateError,
      );

      expect(firestore.events, isEmpty);
    });

    test('uploads voice bytes before the atomic message write', () async {
      final events = <String>[];
      final firestore = _RecordingFirestore(events);
      final uploader = _FakeMediaUploader(events);
      final repository = _repository(firestore, mediaUploader: uploader);
      final bytes = Uint8List.fromList([1, 2, 3, 4]);

      await repository.sendMessage(
        conversationId: 'alice_bob',
        recipientUid: 'bob',
        message: _message(type: MessageType.audio, content: ''),
        media: ChatMediaAttachment(
          bytes: bytes,
          fileName: 'voice_message.wav',
          contentType: 'audio/wav',
        ),
      );

      expect(events.first, 'upload');
      expect(uploader.calls, 1);
      expect(uploader.attachment?.bytes, bytes);
      final message =
          firestore.writes['conversations/alice_bob/messages/message-1']!;
      expect(message['type'], 'audio');
      expect(message['mediaUrl'], 'https://storage.example/voice.wav');
      expect(message['fileName'], 'voice_message.wav');
      expect(message['fileSize'], bytes.length);
    });

    test('does not write a voice message when its upload fails', () async {
      final events = <String>[];
      final firestore = _RecordingFirestore(events);
      final repository = _repository(
        firestore,
        mediaUploader: _FakeMediaUploader(events, error: StateError('upload')),
      );

      await expectLater(
        repository.sendMessage(
          conversationId: 'alice_bob',
          recipientUid: 'bob',
          message: _message(type: MessageType.audio, content: ''),
          media: ChatMediaAttachment(
            bytes: Uint8List.fromList([1]),
            fileName: 'voice_message.wav',
            contentType: 'audio/wav',
          ),
        ),
        throwsStateError,
      );

      expect(events, ['upload']);
      expect(firestore.writes.keys, {'conversations/alice_bob'});
      expect(firestore.writes['conversations/alice_bob']!['participants'], [
        'alice',
        'bob',
      ]);
      expect(
        firestore.writes.keys.where((path) => path.contains('/messages/')),
        isEmpty,
      );
    });
  });
}

ChatRepository _repository(
  _RecordingFirestore firestore, {
  User? user = const _FakeUser(),
  ChatMediaUploader? mediaUploader,
}) {
  return ChatRepository(
    firestore,
    currentUserLookup: () => user,
    mediaUploader: mediaUploader,
  );
}

MessageModel _message({
  String conversationId = 'alice_bob',
  String senderUid = 'mallory',
  MessageType type = MessageType.text,
  String content = 'Hello Bob',
}) {
  return MessageModel(
    id: '',
    conversationId: conversationId,
    senderUid: senderUid,
    senderUsername: 'caller',
    senderDisplayName: 'Caller Controlled',
    content: content,
    type: type,
    createdAt: DateTime(2026, 1, 1),
  );
}

class _FakeUser implements User {
  const _FakeUser({this.uid = 'alice'});

  @override
  final String uid;

  @override
  String? get email => 'alice@example.com';

  @override
  String? get displayName => 'Alice Example';

  @override
  String? get photoURL => 'https://example.com/alice.jpg';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeMediaUploader implements ChatMediaUploader {
  final List<String> events;
  final Object? error;
  ChatMediaAttachment? attachment;
  int calls = 0;

  _FakeMediaUploader(this.events, {this.error});

  @override
  Future<String> upload({
    required String conversationId,
    required ChatMediaAttachment attachment,
  }) async {
    events.add('upload');
    calls++;
    this.attachment = attachment;
    if (error != null) throw error!;
    return 'https://storage.example/voice.wav';
  }
}

class _RecordingFirestore implements FirebaseFirestore {
  final List<String> events;
  final Map<String, Map<String, dynamic>> writes = {};
  final Set<String> mergePaths = {};
  int _nextId = 0;
  late final _RecordingBatch _batch = _RecordingBatch(this);

  _RecordingFirestore([List<String>? events]) : events = events ?? <String>[];

  @override
  WriteBatch batch() {
    events.add('batch');
    return _batch;
  }

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) {
    return _RecordingCollection(collectionPath, this);
  }

  String nextId() => 'message-${++_nextId}';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// Cloud Firestore marks these SDK references sealed; this recording fake is
// intentionally confined to the test process.
// ignore: subtype_of_sealed_class
class _RecordingCollection
    implements CollectionReference<Map<String, dynamic>> {
  @override
  final String path;

  @override
  final _RecordingFirestore firestore;

  _RecordingCollection(this.path, this.firestore);

  @override
  DocumentReference<Map<String, dynamic>> doc([String? documentPath]) {
    return _RecordingDocument(
      '$path/${documentPath ?? firestore.nextId()}',
      firestore,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ignore: subtype_of_sealed_class
class _RecordingDocument implements DocumentReference<Map<String, dynamic>> {
  @override
  final String path;

  @override
  final _RecordingFirestore firestore;

  _RecordingDocument(this.path, this.firestore);

  @override
  String get id => path.split('/').last;

  @override
  CollectionReference<Map<String, dynamic>> collection(String collectionPath) {
    return _RecordingCollection('$path/$collectionPath', firestore);
  }

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    firestore.writes[path] = Map<String, dynamic>.from(data);
    if (options?.merge ?? false) firestore.mergePaths.add(path);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _RecordingBatch implements WriteBatch {
  final _RecordingFirestore firestore;

  _RecordingBatch(this.firestore);

  @override
  void set<T>(DocumentReference<T> document, T data, [SetOptions? options]) {
    final path = document.path;
    firestore.events.add('set:$path');
    firestore.writes[path] = Map<String, dynamic>.from(data as Map);
    if (options?.merge ?? false) firestore.mergePaths.add(path);
  }

  @override
  Future<void> commit() async {
    firestore.events.add('commit');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
