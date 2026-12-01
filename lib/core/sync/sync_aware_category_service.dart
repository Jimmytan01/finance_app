import '../database/app_database.dart';
import '../../features/categories/services/category_service.dart';
import 'sync_service.dart';

class SyncAwareCategoryService extends CategoryService {
  final SyncService? _sync;

  const SyncAwareCategoryService({
    required super.categoryDao,
    required super.userId,
    SyncService? syncService,
  }) : _sync = syncService;

  @override
  Future<Category> createCategory(CategoryInput input) async {
    final created = await super.createCategory(input);
    final sync = _sync;
    if (sync != null) {
      await sync.enqueue(
        tableName: 'categories',
        recordId: created.id,
        operation: 'insert',
        payload: _categoryPayload(created),
      );
    }
    return created;
  }

  @override
  Future<Category> updateCategory(String id, CategoryInput input) async {
    final updated = await super.updateCategory(id, input);
    final sync = _sync;
    if (sync != null) {
      await sync.enqueue(
        tableName: 'categories',
        recordId: updated.id,
        operation: 'update',
        payload: _categoryPayload(updated),
      );
    }
    return updated;
  }

  @override
  Future<void> deleteCategory(String id) async {
    await super.deleteCategory(id);
    final sync = _sync;
    if (sync != null) {
      await sync.enqueue(
        tableName: 'categories',
        recordId: id,
        operation: 'delete',
        payload: {'id': id},
      );
    }
  }

  Map<String, dynamic> _categoryPayload(Category cat) => {
        'id': cat.id,
        'user_id': cat.userId,
        'name': cat.name,
        'icon': cat.icon,
        'color': cat.color,
        'is_default': cat.isDefault,
        'created_at': cat.createdAt.toIso8601String(),
        'updated_at': cat.updatedAt.toIso8601String(),
      };
}
