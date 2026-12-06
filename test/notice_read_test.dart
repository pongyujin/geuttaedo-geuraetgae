import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geuttaedo_geuraetgae/models/life_record.dart';
import 'package:geuttaedo_geuraetgae/services/record_repository.dart';
import 'package:geuttaedo_geuraetgae/state/demo_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'cloud_store_test.dart' show MemoryRepository;

/// 서버 흉내: 사람마다 읽음을 따로 남긴다 (supabase/add_notice_reads.sql)
class ReadServer {
  final reads = <String, Set<String>>{};
  bool down = false; // 표가 없거나 인터넷이 없을 때
}

class ReadMemoryRepository extends MemoryRepository
    implements NoticeReadRepository {
  ReadMemoryRepository(this.server, String user) {
    userKey = user;
  }
  final ReadServer server;

  @override
  Future<Set<String>> loadNoticeReads() async {
    if (server.down) throw StateError('offline');
    return {...?server.reads[userKey]};
  }

  @override
  Future<void> saveNoticeReads(Iterable<String> ids) async {
    if (server.down) throw StateError('offline');
    server.reads.putIfAbsent(userKey!, () => {}).addAll(ids);
  }
}

Notice _notice(String id) => Notice(
  id: id,
  icon: '',
  color: Colors.orange,
  tint: Colors.white,
  title: id,
  sub: '',
  at: DateTime(2026, 12, 1),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('읽음이 서버에 남아 다른 기기 · 다시 설치해도 그대로예요', () async {
    final server = ReadServer();
    final phone = DemoStore(repository: ReadMemoryRepository(server, 'me'));
    await phone.load();
    await phone.markRead([_notice('ai-1')]);
    expect(server.reads['me'], {'ai-1'});

    SharedPreferences.setMockInitialValues({}); // 새 기기
    final ipad = DemoStore(repository: ReadMemoryRepository(server, 'me'));
    await ipad.load();
    expect(ipad.isRead(_notice('ai-1')), isTrue);
  });

  test('읽음은 사람마다 따로예요: 엄마가 읽어도 내 알림은 안 읽음', () async {
    final server = ReadServer()..reads['mom'] = {'ai-1'};
    final store = DemoStore(repository: ReadMemoryRepository(server, 'me'));
    await store.load();
    expect(store.isRead(_notice('ai-1')), isFalse);
  });

  test('서버에 못 올린 읽음은 기기에 두었다가 다음에 올려요', () async {
    final server = ReadServer()..down = true;
    final store = DemoStore(repository: ReadMemoryRepository(server, 'me'));
    await store.load();
    await store.markRead([_notice('prev-1')]);
    expect(store.isRead(_notice('prev-1')), isTrue);
    expect(server.reads['me'], isNull);

    server.down = false;
    final again = DemoStore(repository: ReadMemoryRepository(server, 'me'));
    await again.load();
    expect(again.isRead(_notice('prev-1')), isTrue);
    expect(server.reads['me'], {'prev-1'});
  });

  test('예전에 기기에 남긴 읽음도 옮겨 와요', () async {
    SharedPreferences.setMockInitialValues({
      'notice_read': ['old-1'],
    });
    final server = ReadServer();
    final store = DemoStore(repository: ReadMemoryRepository(server, 'me'));
    await store.load();
    expect(store.isRead(_notice('old-1')), isTrue);
    expect(server.reads['me'], {'old-1'});
  });
}
