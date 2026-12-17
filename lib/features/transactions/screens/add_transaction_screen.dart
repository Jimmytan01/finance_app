// Form input transaksi: tanggal, tempat, list item dinamis.
// Setiap item punya nama, kategori, harga satuan, jumlah, diskon.

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/utils/category_visuals.dart';
import '../../categories/widgets/category_form_sheet.dart';
import '../models/receipt_models.dart';
import '../providers/receipt_providers.dart';
import '../providers/transaction_providers.dart';
import '../services/receipt_picker_service.dart';
import '../services/transaction_service.dart';

class AddTransactionScreen extends ConsumerStatefulWidget {
  final String? editTxId;
  const AddTransactionScreen({super.key, this.editTxId});

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    ref.read(transactionSubmitProvider.notifier).resetPartialReceipt();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final draft = ref.read(receiptDraftProvider.notifier);
      draft.reset();
      if (widget.editTxId == null) {
        unawaited(draft.recoverLostImage());
      } else {
        unawaited(_loadExistingReceipt(widget.editTxId!));
      }
    });
  }

  Future<void> _loadExistingReceipt(String transactionId) async {
    try {
      final receipt = await ref.read(
        receiptForTransactionProvider(transactionId).future,
      );
      if (mounted) {
        ref.read(receiptDraftProvider.notifier).keepExisting(receipt);
      }
    } catch (_) {
      // The attachment panel exposes the provider error and its retry action.
    }
  }

  @override
  Widget build(BuildContext context) {
    final input = ref.watch(addTransactionProvider);
    final notifier = ref.read(addTransactionProvider.notifier);
    final categoriesAsync = ref.watch(categoriesProvider);
    final submitState = ref.watch(transactionSubmitProvider);
    final isEdit = widget.editTxId != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Transaksi' : 'Tambah Transaksi'),
        centerTitle: true,
      ),
      body: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Gagal memuat kategori'),
              TextButton.icon(
                onPressed: () => ref.invalidate(categoriesProvider),
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
        data: (categories) => Form(
          key: _formKey,
          child: _FormWithSaveButton(
            input: input,
            notifier: notifier,
            categories: categories,
            isEdit: isEdit,
            editTxId: widget.editTxId,
            formKey: _formKey,
            submitState: submitState,
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Wrapper Column: scroll area (form) + sticky bar bawah
// ─────────────────────────────────────────────────────────────

class _FormWithSaveButton extends ConsumerWidget {
  final TransactionInput input;
  final AddTransactionNotifier notifier;
  final List<Category> categories;
  final bool isEdit;
  final String? editTxId;
  final GlobalKey<FormState> formKey;
  final AsyncValue<void> submitState;

  const _FormWithSaveButton({
    required this.input,
    required this.notifier,
    required this.categories,
    required this.isEdit,
    required this.editTxId,
    required this.formKey,
    required this.submitState,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            children: [
              _HeaderSection(input: input, notifier: notifier),
              const SizedBox(height: 16),
              _ReceiptAttachmentCard(editTxId: editTxId),
              const SizedBox(height: 24),
              Row(
                children: [
                  Text('Item Pengeluaran',
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  const Spacer(),
                  Text('${input.items.length} item',
                      style: TextStyle(
                          fontSize: 12, color: cs.onSurface.withOpacity(0.45))),
                ],
              ),
              const SizedBox(height: 8),
              ...input.items.asMap().entries.map((e) => _ItemCard(
                    index: e.key,
                    item: e.value,
                    categories: categories,
                    onChanged: (updated) => notifier.updateItem(e.key, updated),
                    onRemove: input.items.length > 1
                        ? () => notifier.removeItem(e.key)
                        : null,
                  )),
              OutlinedButton.icon(
                onPressed: notifier.addItem,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Tambah Item'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
        _StickyBottomBar(
          input: input,
          isEdit: isEdit,
          editTxId: editTxId,
          formKey: formKey,
          submitState: submitState,
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Sticky bar bawah: total + tombol simpan
// ─────────────────────────────────────────────────────────────

class _StickyBottomBar extends ConsumerWidget {
  final TransactionInput input;
  final bool isEdit;
  final String? editTxId;
  final GlobalKey<FormState> formKey;
  final AsyncValue<void> submitState;
  const _StickyBottomBar(
      {required this.input,
      required this.isEdit,
      required this.editTxId,
      required this.formKey,
      required this.submitState});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final hasItems = input.items.any((i) => i.unitPrice > 0);
    final isSubmitting = submitState.isLoading;
    final receiptError = ref.watch(receiptSubmitErrorProvider);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 12,
              offset: const Offset(0, -3)),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
          16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (receiptError != null) ...[
            Text(
              receiptError,
              style: TextStyle(color: cs.error, fontSize: 12),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
          ],
          Row(
            children: [
              Text('Total',
                  style: TextStyle(
                      fontSize: 14, color: cs.onSurface.withOpacity(0.6))),
              const Spacer(),
              Text(
                TransactionService.formatCurrency(input.total),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: hasItems ? cs.primary : cs.onSurface.withOpacity(0.3),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed:
                hasItems && !isSubmitting ? () => _save(context, ref) : null,
            icon: isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : Icon(
                    isEdit ? Icons.check_circle_outline : Icons.save_outlined,
                    size: 20),
            label: Text(
                isSubmitting
                    ? 'Menyimpan...'
                    : receiptError != null
                        ? 'Coba lagi lampiran struk'
                        : isEdit
                            ? 'Simpan Perubahan'
                            : 'Simpan Transaksi',
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              disabledBackgroundColor: cs.surfaceContainerHighest,
            ),
          ),
          if (!hasItems)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Isi minimal satu item dengan harga lebih dari 0',
                style: TextStyle(
                    fontSize: 11, color: cs.onSurface.withOpacity(0.35)),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _save(BuildContext context, WidgetRef ref) async {
    if (!(formKey.currentState?.validate() ?? false)) return;

    final input = ref.read(addTransactionProvider);
    final saved = await ref.read(transactionSubmitProvider.notifier).submit(
          input,
          editTxId: isEdit ? editTxId : null,
        );

    if (saved) {
      final receiptError = ref.read(receiptSubmitErrorProvider);
      if (context.mounted && receiptError == null) {
        Navigator.pop(context);
      }
    } else if (context.mounted) {
      final error = ref.read(transactionSubmitProvider).error;
      if (error != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error.toString().replaceFirst('Exception: ', '')),
          backgroundColor: Theme.of(context).colorScheme.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }
}

class _ReceiptAttachmentCard extends ConsumerWidget {
  const _ReceiptAttachmentCard({required this.editTxId});
  final String? editTxId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(receiptDraftProvider);
    final picker = ref.watch(receiptPickerServiceProvider);
    final remoteAsync = editTxId == null
        ? null
        : ref.watch(receiptForTransactionProvider(editTxId!));
    final existing = draft.existing ?? remoteAsync?.valueOrNull;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.receipt_long_outlined),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Foto struk (opsional)',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                if (draft.selectedImage != null || existing != null)
                  IconButton(
                    tooltip: 'Hapus foto struk',
                    onPressed: () =>
                        ref.read(receiptDraftProvider.notifier).remove(),
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
            if (remoteAsync?.isLoading == true && existing == null)
              const LinearProgressIndicator(),
            if (remoteAsync?.hasError == true)
              Row(
                children: [
                  const Expanded(child: Text('Gagal memuat foto struk')),
                  IconButton(
                    tooltip: 'Coba lagi',
                    onPressed: () => ref
                        .invalidate(receiptForTransactionProvider(editTxId!)),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            if (draft.removeExisting)
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.delete_outline),
                title: Text('Foto akan dihapus saat transaksi disimpan'),
              )
            else if (draft.selectedImage != null)
              _ReceiptPreview(
                path: draft.selectedImage!.sourcePath,
                label: 'Foto baru',
              )
            else if (existing != null)
              _ExistingReceiptPreview(receipt: existing),
            TextButton.icon(
              onPressed: () => _chooseSource(context, ref, picker),
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(existing == null && draft.selectedImage == null
                  ? 'Lampirkan foto struk'
                  : 'Ganti foto struk'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseSource(
    BuildContext context,
    WidgetRef ref,
    ReceiptPickerService picker,
  ) async {
    final source = await showModalBottomSheet<ReceiptImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            if (picker.supportsCamera)
              ListTile(
                leading: const Icon(Icons.camera_alt_outlined),
                title: const Text('Kamera'),
                onTap: () => Navigator.pop(context, ReceiptImageSource.camera),
              ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeri / berkas'),
              onTap: () => Navigator.pop(context, ReceiptImageSource.library),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final image = await picker.pick(source);
      if (image != null) ref.read(receiptDraftProvider.notifier).select(image);
    } on ReceiptCameraPermissionException catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.permanentlyDenied
            ? 'Izin kamera diblokir. Buka pengaturan untuk mengaktifkannya.'
            : 'Izin kamera ditolak. Foto struk tetap bisa dipilih dari galeri.'),
        action: error.permanentlyDenied
            ? SnackBarAction(
                label: 'Buka pengaturan',
                onPressed: () => unawaited(picker.openAppSettings()),
              )
            : null,
      ));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Foto struk tidak dapat dibuka.'),
      ));
    }
  }
}

class _ExistingReceiptPreview extends ConsumerWidget {
  const _ExistingReceiptPreview({required this.receipt});
  final ReceiptAttachment receipt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stateLabel = switch (receipt.syncState) {
      ReceiptSyncState.pendingUpload => 'Menunggu sinkronisasi',
      ReceiptSyncState.uploadError => 'Gagal mengunggah',
      ReceiptSyncState.pendingDelete => 'Menunggu penghapusan',
      ReceiptSyncState.deleted => 'Dihapus',
      ReceiptSyncState.available => 'Foto tersedia',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (receipt.localPath != null)
          _ReceiptPreview(path: receipt.localPath!, label: stateLabel)
        else
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.cloud_download_outlined),
            title: Text(stateLabel),
            subtitle: const Text('Foto tersimpan aman di penyimpanan privat'),
          ),
        if (receipt.syncState == ReceiptSyncState.uploadError)
          TextButton.icon(
            onPressed: () async {
              await ref.read(receiptStorageSyncServiceProvider).syncPending();
              ref.invalidate(
                  receiptForTransactionProvider(receipt.transactionId));
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Coba unggah lagi'),
          ),
      ],
    );
  }
}

class _ReceiptPreview extends StatelessWidget {
  const _ReceiptPreview({required this.path, required this.label});
  final String path;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              File(path),
              width: 72,
              height: 72,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox(
                width: 72,
                height: 72,
                child: Icon(Icons.image_outlined),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
        ],
      );
}

// ─────────────────────────────────────────────────────────────
// Header: tanggal, tempat, catatan
// ─────────────────────────────────────────────────────────────

class _HeaderSection extends StatefulWidget {
  final TransactionInput input;
  final AddTransactionNotifier notifier;
  const _HeaderSection({required this.input, required this.notifier});

  @override
  State<_HeaderSection> createState() => _HeaderSectionState();
}

class _HeaderSectionState extends State<_HeaderSection> {
  late bool _showNotes;

  @override
  void initState() {
    super.initState();
    _showNotes = widget.input.notes?.trim().isNotEmpty ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final input = widget.input;
    final notifier = widget.notifier;
    return Column(
      children: [
        InkWell(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: input.date,
              firstDate: DateTime(2020),
              lastDate: DateTime.now(),
            );
            if (picked != null) notifier.setDate(picked);
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              border: Border.all(color: cs.outline.withOpacity(0.5)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today, size: 18, color: cs.primary),
                const SizedBox(width: 12),
                Text(TransactionService.formatDate(input.date),
                    style: Theme.of(context).textTheme.bodyMedium),
                const Spacer(),
                Icon(Icons.chevron_right,
                    size: 18, color: cs.onSurface.withOpacity(0.4)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          initialValue: input.placeName,
          onChanged: notifier.setPlaceName,
          decoration: _inputDec(context, 'Tempat (opsional)',
              icon: Icons.place_outlined),
        ),
        const SizedBox(height: 8),
        if (!_showNotes)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => setState(() => _showNotes = true),
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Tambah catatan'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          )
        else ...[
          const SizedBox(height: 4),
          TextFormField(
            initialValue: input.notes,
            onChanged: notifier.setNotes,
            maxLines: 2,
            decoration:
                _inputDec(context, 'Catatan (opsional)', icon: Icons.notes),
          ),
        ],
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────
// Kartu satu item — dengan toggle diskon Rp / %
// ─────────────────────────────────────────────────────────────

class _ItemCard extends StatefulWidget {
  final int index;
  final TransactionItemInput item;
  final List<Category> categories;
  final ValueChanged<TransactionItemInput> onChanged;
  final VoidCallback? onRemove;

  const _ItemCard({
    required this.index,
    required this.item,
    required this.categories,
    required this.onChanged,
    this.onRemove,
  });

  @override
  State<_ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends State<_ItemCard> {
  late TextEditingController _nameCtrl;
  late TextEditingController _priceCtrl;
  late TextEditingController _qtyCtrl;
  late TextEditingController _discCtrl;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.item.name);
    _priceCtrl = TextEditingController(
        text: widget.item.unitPrice > 0
            ? widget.item.unitPrice.toStringAsFixed(0)
            : '');
    _qtyCtrl = TextEditingController(
        text: widget.item.quantity
            .toStringAsFixed(widget.item.quantity % 1 == 0 ? 0 : 2));
    _discCtrl = TextEditingController(
        text: widget.item.discountValue > 0
            ? widget.item.discountValue
                .toStringAsFixed(widget.item.discountType == 'percent' ? 1 : 0)
            : '');
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _priceCtrl.dispose();
    _qtyCtrl.dispose();
    _discCtrl.dispose();
    super.dispose();
  }

  void _emitBasic() {
    widget.onChanged(widget.item.copyWith(
      name: _nameCtrl.text,
      unitPrice: double.tryParse(_priceCtrl.text) ?? 0,
      quantity: double.tryParse(_qtyCtrl.text) ?? 1,
      discountValue: double.tryParse(_discCtrl.text) ?? 0,
    ));
  }

  void _changeQuantity(int change) {
    final current = double.tryParse(_qtyCtrl.text) ?? 1;
    final next =
        change < 0 ? (current - 1 < 1 ? 1 : current - 1) : current + change;
    final text = next % 1 == 0
        ? next.toStringAsFixed(0)
        : next
            .toStringAsFixed(3)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');
    _qtyCtrl.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _emitBasic();
  }

  Widget _buildPriceField(BuildContext context) => TextFormField(
        key: ValueKey('transaction-item-price-${widget.index}'),
        controller: _priceCtrl,
        onChanged: (_) => _emitBasic(),
        validator: (value) {
          final price = double.tryParse(value ?? '');
          return price != null && price > 0
              ? null
              : 'Harga harus lebih dari 0.';
        },
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: _inputDec(context, 'Harga satuan (Rp) *',
            icon: Icons.payments_outlined),
      );

  Widget _buildQuantityField(BuildContext context) {
    final quantity = double.tryParse(_qtyCtrl.text) ?? 1;

    return Row(
      children: [
        IconButton(
          tooltip: 'Kurangi jumlah (minimum 1)',
          onPressed: quantity > 1 ? () => _changeQuantity(-1) : null,
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        Expanded(
          child: TextFormField(
            key: ValueKey('transaction-item-quantity-${widget.index}'),
            controller: _qtyCtrl,
            textAlign: TextAlign.center,
            onChanged: (_) => _emitBasic(),
            validator: (value) {
              final quantity = double.tryParse(value ?? '');
              return quantity != null && quantity > 0
                  ? null
                  : 'Jumlah harus lebih dari 0.';
            },
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,3}'))
            ],
            decoration: _inputDec(context, 'Jumlah *'),
          ),
        ),
        IconButton(
          tooltip: 'Tambah jumlah',
          onPressed: () => _changeQuantity(1),
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final item = widget.item;

    final sortedCats = [...widget.categories]..sort((a, b) {
        if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

    // Preview diskon dalam Rp untuk ditampilkan
    final discountRp = item.discountAmount;
    final hasDiscount = discountRp > 0;
    final grossSubtotal = item.unitPrice * item.quantity;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header kartu
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: cs.secondaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text('Item ${widget.index + 1}',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: cs.onSecondaryContainer)),
                ),
                const Spacer(),
                if (widget.onRemove != null)
                  IconButton(
                    icon: Icon(Icons.delete_outline, size: 20, color: cs.error),
                    onPressed: widget.onRemove,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
              ],
            ),
            const SizedBox(height: 10),

            // Nama barang
            TextFormField(
              key: ValueKey('transaction-item-name-${widget.index}'),
              controller: _nameCtrl,
              onChanged: (_) => _emitBasic(),
              validator: (value) => value?.trim().isNotEmpty == true
                  ? null
                  : 'Nama item wajib diisi.',
              decoration: _inputDec(context, 'Nama barang / jasa *'),
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 10),

            // Kategori chips
            Text('Kategori',
                style: TextStyle(
                    fontSize: 12, color: cs.onSurface.withOpacity(0.6))),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ...sortedCats.map((cat) {
                  final isSelected = item.categoryId == cat.id;
                  final catColor = CategoryVisuals.hexToColor(cat.color);
                  final catIcon = CategoryVisuals.iconFromString(cat.icon);
                  return GestureDetector(
                    onTap: () => widget.onChanged(item.copyWith(
                      categoryId: isSelected ? null : cat.id,
                      clearCategory: isSelected,
                    )),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? catColor.withOpacity(0.15)
                            : cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isSelected
                              ? catColor
                              : cs.outline.withOpacity(0.2),
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (catIcon != null) ...[
                            Icon(catIcon,
                                size: 16,
                                color: isSelected
                                    ? catColor
                                    : cs.onSurface.withOpacity(0.45)),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            cat.name,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              color: isSelected
                                  ? catColor
                                  : cs.onSurface.withOpacity(0.7),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                ActionChip(
                  key: ValueKey('add-category-inline-${widget.index}'),
                  avatar: Icon(Icons.add, size: 16, color: cs.primary),
                  label: Text(
                    'Tambah',
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  side: BorderSide(color: cs.primary.withOpacity(0.4)),
                  backgroundColor: cs.primary.withOpacity(0.06),
                  onPressed: () async {
                    final created = await showCategoryFormSheet(context);
                    if (created != null && mounted) {
                      widget.onChanged(item.copyWith(categoryId: created.id));
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Harga dan quantity menyesuaikan lebar form. Di layar sempit,
            // quantity mendapat satu baris penuh agar tombol tetap mudah ditekan.
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 600) {
                  return Column(
                    children: [
                      _buildPriceField(context),
                      const SizedBox(height: 10),
                      _buildQuantityField(context),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(flex: 3, child: _buildPriceField(context)),
                    const SizedBox(width: 10),
                    Expanded(flex: 2, child: _buildQuantityField(context)),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),

            // ── Diskon dengan toggle Rp / % ───────────────
            Text('Diskon (opsional)',
                style: TextStyle(
                    fontSize: 12, color: cs.onSurface.withOpacity(0.6))),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Toggle Rp / %
                Container(
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: ['flat', 'percent'].map((type) {
                      final isActive = item.discountType == type;
                      final label = type == 'flat' ? 'Rp' : '%';
                      return GestureDetector(
                        onTap: () {
                          // Saat ganti tipe, reset nilai diskon ke 0
                          // supaya tidak ada miskomunikasi "50" yang tadinya
                          // Rp 50 tiba-tiba jadi 50%
                          _discCtrl.clear();
                          widget.onChanged(item.copyWith(
                            discountType: type,
                            discountValue: 0,
                          ));
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 11),
                          decoration: BoxDecoration(
                            color: isActive
                                ? cs.primaryContainer
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: isActive
                                  ? cs.onPrimaryContainer
                                  : cs.onSurface.withOpacity(0.45),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(width: 8),
                // Input nilai diskon
                Expanded(
                  child: TextFormField(
                    controller: _discCtrl,
                    onChanged: (_) => _emitBasic(),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'^\d+\.?\d{0,2}'))
                    ],
                    decoration: _inputDec(
                      context,
                      item.discountType == 'flat'
                          ? 'Jumlah diskon (Rp)'
                          : 'Persentase (0–100)',
                    ),
                  ),
                ),
              ],
            ),

            // Preview diskon dalam Rp (tampil kalau ada diskon)
            if (hasDiscount)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Icon(Icons.discount_outlined,
                        size: 13, color: Colors.green.shade600),
                    const SizedBox(width: 4),
                    Text(
                      'Hemat ${TransactionService.formatCurrency(discountRp)}',
                      style: TextStyle(
                          fontSize: 12,
                          color: Colors.green.shade600,
                          fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),

            // Subtotal
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withOpacity(0.4),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Text('Subtotal',
                      style: TextStyle(
                          fontSize: 13, color: cs.onSurface.withOpacity(0.6))),
                  const Spacer(),
                  // Kalau ada diskon, tampilkan harga coret
                  if (hasDiscount) ...[
                    Text(
                      TransactionService.formatCurrency(grossSubtotal),
                      style: TextStyle(
                        fontSize: 11,
                        color: cs.onSurface.withOpacity(0.35),
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    TransactionService.formatCurrency(item.subtotal),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: cs.primary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Helpers ──────────────────────────────────────────────────
InputDecoration _inputDec(BuildContext context, String label,
        {IconData? icon}) =>
    InputDecoration(
      labelText: label,
      prefixIcon: icon != null ? Icon(icon, size: 20) : null,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(
              color: Theme.of(context).colorScheme.outline.withOpacity(0.5))),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      isDense: true,
    );
