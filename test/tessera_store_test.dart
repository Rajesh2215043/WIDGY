import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tessera/src/features/widgets/data/tessera_store.dart';
import 'package:tessera/src/features/widgets/models/widget_style.dart';

import 'support/fake_app.dart';

void main() {
  test(
    'the v0.1 migration marker is independent of the style schema',
    () async {
      // A user who already migrated to schema v2 stays migrated after the style
      // schema moves on to v3.
      expect(WidgetStyle.version, greaterThan(2));
      SharedPreferences.setMockInitialValues({'schema': 2});
      final prefs = await SharedPreferences.getInstance();
      final store = await TesseraStore.open(prefs, MemoryDocuments());
      expect(store.migrated, isTrue);
    },
  );

  test('a fresh install has not run the v0.1 migration', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final store = await TesseraStore.open(prefs, MemoryDocuments());
    expect(store.migrated, isFalse);
    await store.markMigrated();
    expect(store.migrated, isTrue);
    expect(
      (await TesseraStore.open(prefs, MemoryDocuments())).migrated,
      isTrue,
    );
  });
}
