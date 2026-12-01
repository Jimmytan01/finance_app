import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/providers/database_providers.dart';
import '../../transactions/providers/transaction_providers.dart';
import '../services/category_service.dart';

final categoryServiceProvider = Provider<CategoryService>((ref) {
  return CategoryService(
    categoryDao: ref.watch(categoryDaoProvider),
    userId: ref.watch(currentUserIdProvider),
  );
});

class CategoryMutationController {
  final Ref _ref;
  const CategoryMutationController(this._ref);

  Future<Category> createCategory(CategoryInput input) async {
    final created = await _ref.read(categoryServiceProvider).createCategory(input);
    _ref.read(syncTickProvider.notifier).state++;
    return created;
  }

  Future<Category> updateCategory(String id, CategoryInput input) async {
    final updated =
        await _ref.read(categoryServiceProvider).updateCategory(id, input);
    _ref.read(syncTickProvider.notifier).state++;
    return updated;
  }

  Future<void> deleteCategory(String id) async {
    await _ref.read(categoryServiceProvider).deleteCategory(id);
    _ref.read(syncTickProvider.notifier).state++;
  }
}

final categoryMutationProvider = Provider<CategoryMutationController>((ref) {
  return CategoryMutationController(ref);
});
