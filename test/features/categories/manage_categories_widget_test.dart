import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:finance_app/core/database/app_database.dart';
import 'package:finance_app/core/providers/database_providers.dart';
import 'package:finance_app/features/categories/screens/manage_categories_screen.dart';
import 'package:finance_app/features/transactions/providers/transaction_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  const userId = 'user-1';

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  Widget buildApp() {
    return ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        currentUserIdProvider.overrideWithValue(userId),
      ],
      child: const MaterialApp(
        home: ManageCategoriesScreen(),
      ),
    );
  }

  testWidgets('creates a custom category with no-icon option from UI',
      (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-category-fab')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('category-name-field')),
      'Kopi',
    );
    await tester.tap(find.byKey(const ValueKey('category-icon-none')));
    await tester.pump();

    await tester.tap(find.byKey(const ValueKey('category-save-button')));
    await tester.pumpAndSettle();

    expect(find.text('Kopi'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);
    expect(find.byType(CircleAvatar), findsNothing);
  });

  testWidgets('picks a custom color from color picker dialog', (tester) async {
    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('add-category-fab')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('category-name-field')),
      'Hobi',
    );
    await tester.tap(find.byKey(const ValueKey('custom-color-picker-button')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('color-picker-hex-field')),
      'FF00AA',
    );
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('color-picker-confirm')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('category-save-button')));
    await tester.pumpAndSettle();

    final saved = await db.select(db.categories).getSingle();
    expect(saved.name, 'Hobi');
    expect(saved.color, '#FF00AA');
  });

  testWidgets('blocks deleting a category that is still used by transactions',
      (tester) async {
    await db.into(db.categories).insert(
          CategoriesCompanion.insert(
            id: const Value('cat-used'),
            userId: userId,
            name: 'Makan',
            icon: const Value('restaurant'),
            color: const Value('#EF9F27'),
            isDefault: const Value(true),
          ),
        );
    await db.into(db.transactions).insert(
          TransactionsCompanion.insert(
            id: const Value('tx-1'),
            userId: userId,
            date: DateTime(2026, 12, 1),
            totalAmount: const Value(15000),
          ),
        );
    await db.into(db.transactionItems).insert(
          TransactionItemsCompanion.insert(
            id: const Value('item-1'),
            transactionId: 'tx-1',
            categoryId: const Value('cat-used'),
            name: 'Nasi Goreng',
            unitPrice: const Value(15000),
            subtotal: const Value(15000),
          ),
        );

    await tester.pumpWidget(buildApp());
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('delete-category-cat-used')));
    await tester.pumpAndSettle();

    expect(find.text('Hapus kategori?'), findsOneWidget);
    await tester.tap(find.text('Hapus'));
    await tester.pumpAndSettle();

    expect(find.text('Kategori masih digunakan'), findsOneWidget);
    expect(find.text('Makan'), findsOneWidget);
  });
}
