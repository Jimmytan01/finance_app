import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/category_visuals.dart';
import '../../transactions/providers/transaction_providers.dart';
import '../providers/category_providers.dart';
import '../services/category_service.dart';
import '../widgets/category_form_sheet.dart';

class ManageCategoriesScreen extends ConsumerWidget {
  const ManageCategoriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Kategori'),
        centerTitle: true,
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('add-category-fab'),
        onPressed: () => showCategoryFormSheet(context),
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
      body: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Gagal memuat kategori'),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: () => ref.invalidate(categoriesProvider),
                child: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
        data: (categories) {
          if (categories.isEmpty) {
            return const Center(
              child: Text('Belum ada kategori. Tekan Tambah untuk membuat.'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
            itemCount: categories.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final cat = categories[index];
              return _CategoryTile(
                category: cat,
                onEdit: () => showCategoryFormSheet(
                  context,
                  existingCategory: cat,
                ),
                onDelete: () => _confirmAndDelete(context, ref, cat),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _confirmAndDelete(
    BuildContext context,
    WidgetRef ref,
    Category cat,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus kategori?'),
        content: Text('Kategori "${cat.name}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;

    try {
      await ref.read(categoryMutationProvider).deleteCategory(cat.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Kategori "${cat.name}" dihapus.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } on CategoryInUseException catch (e) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Kategori masih digunakan'),
          content: Text(
            'Kategori "${cat.name}" masih digunakan oleh ${e.itemCount} item transaksi.\n\n'
            'Pindahkan atau ubah kategori pada item transaksi tersebut terlebih dahulu sebelum menghapus.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Gagal menghapus kategori.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _CategoryTile extends StatelessWidget {
  final Category category;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _CategoryTile({
    required this.category,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = CategoryVisuals.hexToColor(category.color);
    final iconData = CategoryVisuals.iconFromString(category.icon);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      child: ListTile(
        onTap: onEdit,
        leading: iconData != null
            ? CircleAvatar(
                backgroundColor: color.withOpacity(0.16),
                child: Icon(iconData, color: color, size: 20),
              )
            : null,
        title: Text(
          category.name,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: iconData == null ? color : null,
          ),
        ),
        subtitle: Text(
          category.isDefault ? 'Default' : 'Custom',
          style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: ValueKey('edit-category-${category.id}'),
              icon: const Icon(Icons.edit_outlined, size: 20),
              tooltip: 'Edit',
              onPressed: onEdit,
            ),
            IconButton(
              key: ValueKey('delete-category-${category.id}'),
              icon: Icon(Icons.delete_outline, size: 20, color: cs.error),
              tooltip: 'Hapus',
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
