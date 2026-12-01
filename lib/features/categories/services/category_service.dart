import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/category_visuals.dart';

class CategoryValidationException implements Exception {
  final String message;
  const CategoryValidationException(this.message);

  @override
  String toString() => message;
}

class CategoryInUseException implements Exception {
  final int itemCount;
  const CategoryInUseException(this.itemCount);

  @override
  String toString() =>
      'Kategori masih digunakan oleh $itemCount item transaksi. '
      'Pindahkan atau ubah kategori item tersebut terlebih dahulu.';
}

class CategoryInput {
  final String name;
  final String icon;
  final String color;

  const CategoryInput({
    required this.name,
    required this.icon,
    required this.color,
  });
}

class CategoryService {
  static const int maxNameLength = 30;

  final CategoryDao _categoryDao;
  final String userId;

  const CategoryService({
    required CategoryDao categoryDao,
    required this.userId,
  }) : _categoryDao = categoryDao;

  Future<Category> createCategory(CategoryInput input) async {
    final trimmedName = await _validateInput(input);
    final now = DateTime.now();
    final id = const Uuid().v4();

    final companion = CategoriesCompanion.insert(
      id: Value(id),
      userId: userId,
      name: trimmedName,
      icon: Value(_normalizeIcon(input.icon)),
      color: Value(_normalizeColor(input.color)),
      isDefault: const Value(false),
      createdAt: Value(now),
      updatedAt: Value(now),
    );

    await _categoryDao.upsertCategory(companion);
    final created = await _categoryDao.getById(id);
    if (created == null) {
      throw StateError('Created category $id could not be read back');
    }
    return created;
  }

  Future<Category> updateCategory(String id, CategoryInput input) async {
    final existing = await _categoryDao.getById(id);
    if (existing == null) {
      throw const CategoryValidationException('Kategori tidak ditemukan.');
    }

    final trimmedName = await _validateInput(input, excludeId: id);
    final now = DateTime.now();

    final companion = CategoriesCompanion(
      id: Value(id),
      userId: Value(existing.userId),
      name: Value(trimmedName),
      icon: Value(_normalizeIcon(input.icon)),
      color: Value(_normalizeColor(input.color)),
      isDefault: Value(existing.isDefault),
      createdAt: Value(existing.createdAt),
      updatedAt: Value(now),
    );

    await _categoryDao.upsertCategory(companion);
    final updated = await _categoryDao.getById(id);
    if (updated == null) {
      throw StateError('Updated category $id could not be read back');
    }
    return updated;
  }

  Future<void> deleteCategory(String id) async {
    final existing = await _categoryDao.getById(id);
    if (existing == null) {
      throw const CategoryValidationException('Kategori tidak ditemukan.');
    }

    final usageCount = await _categoryDao.countTransactionItemsByCategory(id);
    if (usageCount > 0) {
      throw CategoryInUseException(usageCount);
    }

    await _categoryDao.deleteById(id);
  }

  Future<String> _validateInput(
    CategoryInput input, {
    String? excludeId,
  }) async {
    final trimmed = input.name.trim();
    if (trimmed.isEmpty) {
      throw const CategoryValidationException('Nama kategori wajib diisi.');
    }
    if (trimmed.length > maxNameLength) {
      throw const CategoryValidationException(
        'Nama kategori maksimal $maxNameLength karakter.',
      );
    }

    final isTaken = await _categoryDao.isNameTaken(
      userId,
      trimmed,
      excludeId: excludeId,
    );
    if (isTaken) {
      throw const CategoryValidationException('Nama kategori sudah ada.');
    }

    return trimmed;
  }

  String _normalizeIcon(String icon) {
    final trimmed = icon.trim();
    return trimmed.isEmpty ? CategoryVisuals.noIconKey : trimmed;
  }

  String _normalizeColor(String color) {
    final trimmed = color.trim();
    return trimmed.isEmpty ? CategoryVisuals.defaultColorHex : trimmed;
  }
}
