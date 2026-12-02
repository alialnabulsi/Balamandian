import 'package:balamandian/data/services/campus_history_store.dart';
import 'package:balamandian/ui/map/view_models/campus_recents.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Recents deduplicate routes, isolate accounts and persist removals',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      const store = CampusHistoryStore();
      final model = CampusRecents(store);
      addTearDown(model.dispose);
      const route = (place: 'library', from: 'main-gate', gps: false);
      const place = (place: 'gymnasium', from: null, gps: false);
      model.bind('first');
      model.record(route);
      model.record(route);
      await Future<void>.delayed(Duration.zero);
      expect(model.entries, [route]);
      model.bind('second');
      expect(model.entries, isEmpty);
      model.record(place);
      await Future<void>.delayed(Duration.zero);
      expect(model.entries, [place]);
      model.bind('first');
      await Future<void>.delayed(Duration.zero);
      expect(model.entries, [route]);
      model.remove(route);
      await Future<void>.delayed(Duration.zero);
      expect(await store.read('first'), isEmpty);
      model.bind('second');
      await Future<void>.delayed(Duration.zero);
      expect(model.entries, [place]);
      model.clear();
      await Future<void>.delayed(Duration.zero);
      expect(await store.read('second'), isEmpty);
    },
  );
}
