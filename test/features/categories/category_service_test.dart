import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:finance_app/core/database/app_database.dart';
import 'package:finance_app/core/sync/sync_aware_category_service.dart';
import 'package:finance_app/core/sync/sync_service.dart';
import 'package:finance_app/core/utils/category_visuals.dart';
import 'package:finance_app/features/categories/services/category_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late CategoryDao categoryDao;
  late CategoryService service;

  const userId = 'user-1';

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    categoryDao = CategoryDao(db);
    service = CategoryService(categoryDao: categoryDao, userId: userId);
  });

  tearDown(() async {
    await db.close();
  });

  group('CategoryService', () {
    test('creates a custom category including no-icon option', () async {
      final created = await service.createCategory(
        const CategoryInput(
          name: '  Kopi Pagi  ',
          icon: CategoryVisuals.noIconKey,
          color: '#8B5CF6',
        ),
      );

      expect(created.name, 'Kopi Pagi');
      expect(created.icon, CategoryVisuals.noIconKey);
      expect(created.color, '#8B5CF6');
      expect(created.isDefault, isFalse);
      expect(CategoryVisuals.iconFromString(created.icon), isNull);
    });

    test('rejects empty name, name > 30 chars, and duplicate case-insensitive',
        () async {
      await service.createCategory(
        const CategoryInput(
          name: 'Hiburan',
          icon: 'movie',
          color: '#378ADD',
        ),
      );

      await expectLater(
        service.createCategory(
          const CategoryInput(name: '   ', icon: 'movie', color: '#378ADD'),
        ),
        throwsA(isA<CategoryValidationException>()),
      );

      await expectLater(
        service.createCategory(
          CategoryInput(
            name: 'A' * 31,
            icon: 'movie',
            color: '#378ADD',
          ),
        ),
        throwsA(isA<CategoryValidationException>()),
      );

      await expectLater(
        service.createCategory(
          const CategoryInput(
            name: 'hiburan',
            icon: 'coffee',
            color: '#EF9F27',
          ),
        ),
        throwsA(isA<CategoryValidationException>()),
      );
    });

    test('updates category including default category and checks uniqueness',
        () async {
      await categoryDao.upsertCategory(
        CategoriesCompanion.insert(
          id: const Value('default-1'),
          userId: userId,
          name: 'Makan',
          icon: const Value('restaurant'),
          color: const Value('#EF9F27'),
          isDefault: const Value(true),
        ),
      );
      await service.createCategory(
        const CategoryInput(
          name: 'Ngopi',
          icon: 'coffee',
          color: '#1D9E75',
        ),
      );

      final updated = await service.updateCategory(
        'default-1',
        const CategoryInput(
          name: 'Makan & Minum',
          icon: CategoryVisuals.noIconKey,
          color: '#EF4444',
        ),
      );
      expect(updated.name, 'Makan & Minum');
      expect(updated.icon, CategoryVisuals.noIconKey);
      expect(updated.isDefault, isTrue);

      await expectLater(
        service.updateCategory(
          'default-1',
          const CategoryInput(name: 'ngopi', icon: 'coffee', color: '#EF4444'),
        ),
        throwsA(isA<CategoryValidationException>()),
      );
    });

    test('deletes unused category and blocks deleting category in use',
        () async {
      final unused = await service.createCategory(
        const CategoryInput(name: 'Sementara', icon: 'home', color: '#378ADD'),
      );
      await service.deleteCategory(unused.id);
      expect(await categoryDao.getById(unused.id), isNull);

      final used = await service.createCategory(
        const CategoryInput(name: 'Transport', icon: 'directions_car', color: '#378ADD'),
      );
      await db.into(db.transactions).insert(
            TransactionsCompanion.insert(
              id: const Value('tx-1'),
              userId: userId,
              date: DateTime(2026, 12, 1),
              totalAmount: const Value(25000),
            ),
          );
      await db.into(db.transactionItems).insert(
            TransactionItemsCompanion.insert(
              id: const Value('item-1'),
              transactionId: 'tx-1',
              categoryId: Value(used.id),
              name: 'Gojek',
              unitPrice: const Value(25000),
              subtotal: const Value(25000),
            ),
          );

      await expectLater(
        service.deleteCategory(used.id),
        throwsA(
          isA<CategoryInUseException>().having((e) => e.itemCount, 'itemCount', 1),
        ),
      );
      expect(await categoryDao.getById(used.id), isNotNull);

      // Setelah transaksi dihapus, kategori harus bisa dihapus
      await TransactionDao(db).deleteTransaction('tx-1');
      await service.deleteCategory(used.id);
      expect(await categoryDao.getById(used.id), isNull);
    });
  });

  group('SyncAwareCategoryService', () {
    test('enqueues insert, update, and delete operations to SyncQueue',
        () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (call) async => ['none'],
      );
      final syncService = SyncService(
        db: db,
        supabase: SupabaseClient('https://example.supabase.co', 'anon-key'),
        userId: userId,
        deviceId: 'device-1',
      );
      final syncAware = SyncAwareCategoryService(
        categoryDao: categoryDao,
        userId: userId,
        syncService: syncService,
      );

      final created = await syncAware.createCategory(
        const CategoryInput(name: 'Investasi', icon: 'savings', color: '#1D9E75'),
      );
      await syncAware.updateCategory(
        created.id,
        const CategoryInput(
          name: 'Tabungan',
          icon: CategoryVisuals.noIconKey,
          color: '#378ADD',
        ),
      );
      await syncAware.deleteCategory(created.id);

      final pending = await SyncQueueDao(db).getPending();
      expect(pending.length, 3);
      expect(pending.map((p) => p.operation).toList(), [
        'insert',
        'update',
        'delete',
      ]);
      expect(pending.every((p) => p.targetTable == 'categories'), isTrue);
    });
  });
}
