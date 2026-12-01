import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/category_visuals.dart';
import '../providers/category_providers.dart';
import '../services/category_service.dart';
import 'color_picker_dialog.dart';

/// Shows a modal bottom sheet to create or edit a category.
/// Returns the created/updated [Category], or `null` if cancelled.
Future<Category?> showCategoryFormSheet(
  BuildContext context, {
  Category? existingCategory,
}) {
  return showModalBottomSheet<Category>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => CategoryFormSheet(existingCategory: existingCategory),
  );
}

class CategoryFormSheet extends ConsumerStatefulWidget {
  final Category? existingCategory;

  const CategoryFormSheet({super.key, this.existingCategory});

  @override
  ConsumerState<CategoryFormSheet> createState() => _CategoryFormSheetState();
}

class _CategoryFormSheetState extends ConsumerState<CategoryFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late String _selectedIcon;
  late String _selectedColor;
  bool _isSaving = false;
  String? _errorText;

  bool get _isEditing => widget.existingCategory != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingCategory;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _selectedIcon = existing?.icon ?? CategoryVisuals.curatedIcons.first.key;
    _selectedColor = existing?.color ?? CategoryVisuals.curatedColors.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    final input = CategoryInput(
      name: _nameController.text.trim(),
      icon: _selectedIcon,
      color: _selectedColor,
    );

    try {
      final mutation = ref.read(categoryMutationProvider);
      final Category saved;
      if (_isEditing) {
        saved = await mutation.updateCategory(widget.existingCategory!.id, input);
      } else {
        saved = await mutation.createCategory(input);
      }
      if (mounted) {
        Navigator.of(context).pop(saved);
      }
    } on CategoryValidationException catch (e) {
      if (mounted) {
        setState(() {
          _errorText = e.message;
          _isSaving = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _errorText = 'Gagal menyimpan kategori. Coba lagi.';
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final previewColor = CategoryVisuals.hexToColor(_selectedColor);
    final previewIcon = CategoryVisuals.iconFromString(_selectedIcon);
    final previewName = _nameController.text.trim().isEmpty
        ? 'Nama Kategori'
        : _nameController.text.trim();

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: cs.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _isEditing ? 'Edit Kategori' : 'Tambah Kategori',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 16),

              // Live preview chip
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: previewColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: previewColor, width: 1.5),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (previewIcon != null) ...[
                        Icon(previewIcon, size: 18, color: previewColor),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        previewName,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: previewColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              TextFormField(
                key: const ValueKey('category-name-field'),
                controller: _nameController,
                maxLength: CategoryService.maxNameLength,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() => _errorText = null),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Nama kategori wajib diisi.';
                  }
                  if (trimmed.length > CategoryService.maxNameLength) {
                    return 'Maksimal ${CategoryService.maxNameLength} karakter.';
                  }
                  return null;
                },
                decoration: InputDecoration(
                  labelText: 'Nama kategori *',
                  errorText: _errorText,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Text(
                'Warna',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ...CategoryVisuals.curatedColors.map((hex) {
                    final color = CategoryVisuals.hexToColor(hex);
                    final isSelected =
                        _selectedColor.toUpperCase() == hex.toUpperCase();
                    return GestureDetector(
                      onTap: () => setState(() => _selectedColor = hex),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color:
                                isSelected ? cs.onSurface : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: isSelected
                            ? const Icon(Icons.check,
                                size: 18, color: Colors.white)
                            : null,
                      ),
                    );
                  }),
                  Builder(
                    builder: (context) {
                      final isCustomSelected = !CategoryVisuals.curatedColors
                          .any((c) =>
                              c.toUpperCase() == _selectedColor.toUpperCase());
                      return Tooltip(
                        message: 'Pilih warna lain',
                        child: GestureDetector(
                          key: const ValueKey('custom-color-picker-button'),
                          onTap: () async {
                            final picked = await showColorPickerDialog(
                              context,
                              initialColor: previewColor,
                            );
                            if (picked != null && mounted) {
                              setState(() => _selectedColor = picked);
                            }
                          },
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: isCustomSelected
                                  ? null
                                  : const SweepGradient(
                                      colors: [
                                        Colors.red,
                                        Colors.yellow,
                                        Colors.green,
                                        Colors.cyan,
                                        Colors.blue,
                                        Colors.purple,
                                        Colors.red,
                                      ],
                                    ),
                              color: isCustomSelected ? previewColor : null,
                              border: Border.all(
                                color: isCustomSelected
                                    ? cs.onSurface
                                    : cs.outlineVariant,
                                width: isCustomSelected ? 2.5 : 1,
                              ),
                            ),
                            child: Icon(
                              Icons.colorize,
                              size: 16,
                              color: isCustomSelected
                                  ? (previewColor.computeLuminance() > 0.5
                                      ? Colors.black87
                                      : Colors.white)
                                  : Colors.white,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
              const SizedBox(height: 18),

              Text(
                'Ikon',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  // Opsi Tanpa Ikon
                  _IconChoiceChip(
                    key: const ValueKey('category-icon-none'),
                    icon: Icons.block,
                    label: 'Tanpa Ikon',
                    isSelected: _selectedIcon == CategoryVisuals.noIconKey,
                    selectedColor: previewColor,
                    onTap: () => setState(
                      () => _selectedIcon = CategoryVisuals.noIconKey,
                    ),
                  ),
                  ...CategoryVisuals.curatedIcons.map((item) {
                    return _IconChoiceChip(
                      key: ValueKey('category-icon-${item.key}'),
                      icon: item.icon,
                      label: item.label,
                      isSelected: _selectedIcon == item.key,
                      selectedColor: previewColor,
                      onTap: () => setState(() => _selectedIcon = item.key),
                    );
                  }),
                ],
              ),
              const SizedBox(height: 22),

              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  key: const ValueKey('category-save-button'),
                  onPressed: _isSaving ? null : _submit,
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(_isEditing ? 'Simpan Perubahan' : 'Simpan Kategori'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconChoiceChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final Color selectedColor;
  final VoidCallback onTap;

  const _IconChoiceChip({
    super.key,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.selectedColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 72,
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: isSelected
              ? selectedColor.withOpacity(0.14)
              : cs.surfaceContainerHighest.withOpacity(0.6),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? selectedColor : cs.outline.withOpacity(0.2),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? selectedColor : cs.onSurfaceVariant,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                color: isSelected ? selectedColor : cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
