import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/data/repositories/oprec_repository.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';
import 'package:ukm_hub/utils/validators.dart';

/// Berkas yang sudah dipilih untuk satu slot, beserta hasil pengecekannya.
class _PickedFile {
  final XFile file;
  final int size;
  final Uint8List? preview; // isi gambar untuk thumbnail; null untuk PDF
  final String? error; // null artinya valid

  const _PickedFile({
    required this.file,
    required this.size,
    this.preview,
    this.error,
  });
}

/// Form pendaftaran oprec. Dengan [initial], form menjadi mode ubah:
/// field terisi data lama, slot yang sudah berisi berkas tidak wajib dipilih
/// ulang, dan yang dikirim hanya field serta berkas yang berubah (PATCH).
class OprecFormScreen extends StatefulWidget {
  final OprecPost post;
  final OprecRepository repository;
  final Registration? initial;

  const OprecFormScreen({
    super.key,
    required this.post,
    required this.repository,
    this.initial,
  });

  @override
  State<OprecFormScreen> createState() => _OprecFormScreenState();
}

class _OprecFormScreenState extends State<OprecFormScreen> {
  static const _maxFileBytes = 2 * 1024 * 1024;

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _nimController = TextEditingController();
  final _prodiController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _motivationController = TextEditingController();
  final _imagePicker = ImagePicker();

  /// Berkas terpilih, berkunci [RequiredFile.id].
  final Map<String, _PickedFile> _picked = {};
  bool _isSubmitting = false;

  List<RequiredFile> get _slots => widget.post.requiredFiles;

  bool get _isEdit => widget.initial != null;

  /// Berkas yang sudah terkirim sebelumnya (mode ubah), berkunci slot.
  late final Map<String, RegistrationFile> _existing = {
    for (final file in widget.initial?.files ?? const <RegistrationFile>[])
      file.requiredFileId: file,
  };

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    if (initial != null) {
      _nameController.text = initial.name;
      _nimController.text = initial.nim;
      _prodiController.text = initial.prodi;
      _whatsappController.text = initial.whatsapp;
      _motivationController.text = initial.motivation;
    }
  }

  /// Nilai baru bila berbeda dari data lama; null berarti tidak dikirim.
  String? _changed(TextEditingController controller, String old) {
    final value = controller.text.trim();
    return value == old ? null : value;
  }

  bool get _isFormValid =>
      Validators.name(_nameController.text) == null &&
      Validators.nim(_nimController.text) == null &&
      Validators.prodi(_prodiController.text) == null &&
      Validators.whatsapp(_whatsappController.text) == null &&
      Validators.motivation(_motivationController.text) == null &&
      _slots.every((slot) => _validateSlot(slot) == null);

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _prodiController.dispose();
    _whatsappController.dispose();
    _motivationController.dispose();
    super.dispose();
  }

  String? _validateSlot(RequiredFile slot) {
    final picked = _picked[slot.id];
    if (picked == null) {
      if (_existing.containsKey(slot.id)) return null; // berkas lama dipakai
      return slot.isRequired ? 'Berkas wajib diunggah' : null;
    }
    return picked.error;
  }

  static String _extensionOf(String name) =>
      name.contains('.') ? name.split('.').last.toLowerCase() : '';

  Future<void> _pickFromFiles(
    RequiredFile slot,
    FormFieldState<void> field,
  ) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: slot.accept.extensions,
    );
    if (file == null) return; // batal pilih file, tidak perlu update state
    await _setFile(slot, field, file.xFile);
  }

  /// Fitur device: kamera, untuk slot yang menerima gambar.
  Future<void> _pickFromCamera(
    RequiredFile slot,
    FormFieldState<void> field,
  ) async {
    try {
      final photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600, // foto kamera dikecilkan supaya muat di batas 2 MB
        imageQuality: 85,
      );
      if (photo == null) return;
      await _setFile(slot, field, photo);
    } on PlatformException {
      _showMessage(
        'Kamera tidak bisa dibuka. Periksa izin kamera.',
        isError: true,
      );
    }
  }

  Future<void> _setFile(
    RequiredFile slot,
    FormFieldState<void> field,
    XFile file,
  ) async {
    final size = await file.length();
    final extension = _extensionOf(file.name);
    String? error;
    if (!slot.accept.extensions.contains(extension)) {
      error = 'Berkas harus ${slot.accept.label}';
    } else if (size > _maxFileBytes) {
      error = 'Ukuran berkas maksimal 2 MB';
    }
    final isImage =
        error == null && FileAccept.image.extensions.contains(extension);
    final preview = isImage ? await file.readAsBytes() : null;

    if (!mounted) return;
    setState(
      () => _picked[slot.id] = _PickedFile(
        file: file,
        size: size,
        preview: preview,
        error: error,
      ),
    );
    field.didChange(null); // jalankan ulang validasi slot ini
  }

  void _removeFile(RequiredFile slot, FormFieldState<void> field) {
    setState(() => _picked.remove(slot.id));
    field.didChange(null);
  }

  void _showMessage(String text, {bool isError = false}) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(text),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
  }

  Future<void> _submit() async {
    // 1. Validasi dulu
    if (!_formKey.currentState!.validate()) return;

    final initial = widget.initial;
    final files = _picked.map(
      (slotId, picked) => MapEntry(slotId, picked.file),
    );
    String? name, nim, prodi, whatsapp, motivation;
    if (initial != null) {
      name = _changed(_nameController, initial.name);
      nim = _changed(_nimController, initial.nim);
      prodi = _changed(_prodiController, initial.prodi);
      whatsapp = _changed(_whatsappController, initial.whatsapp);
      motivation = _changed(_motivationController, initial.motivation);
      final nothingChanged =
          [name, nim, prodi, whatsapp, motivation].every((v) => v == null) &&
          files.isEmpty;
      if (nothingChanged) {
        _showMessage('Belum ada data yang diubah.');
        return;
      }
    }

    // 2. Mulai loading
    setState(() => _isSubmitting = true);

    try {
      // 3. Kirim lewat repository, maksimal menunggu 15 detik
      final Future<Registration> request = initial == null
          ? widget.repository.submitRegistration(
              post: widget.post,
              name: _nameController.text.trim(),
              nim: _nimController.text.trim(),
              prodi: _prodiController.text.trim(),
              whatsapp: _whatsappController.text.trim(),
              motivation: _motivationController.text.trim(),
              files: files,
            )
          // Mode ubah: hanya field dan slot yang berubah (PATCH).
          : widget.repository.updateRegistration(
              initial.id,
              name: name,
              nim: nim,
              prodi: prodi,
              whatsapp: whatsapp,
              motivation: motivation,
              files: files.isEmpty ? null : files,
            );
      final registration = await request.timeout(const Duration(seconds: 15));

      if (!mounted) return;
      Navigator.pop(context, registration);
    } on RegistrationException catch (e) {
      _showMessage(e.message, isError: true);
    } on TimeoutException {
      _showMessage(
        'Server terlalu lama merespons. Coba lagi beberapa saat.',
        isError: true,
      );
    } catch (_) {
      _showMessage('Terjadi kesalahan tak terduga. Coba lagi.', isError: true);
    } finally {
      // 4. Loading selalu berhenti, sukses maupun gagal
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.oprecFormGradient),
        child: SafeArea(
          child: Form(
            key: _formKey,
            onChanged: () => setState(() {}), // rebuild saat validasi berubah
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    icon: const Icon(Icons.chevron_left, size: 30),
                    color: AppColors.textPrimary,
                    tooltip: 'Kembali',
                    onPressed: () => Navigator.maybePop(context),
                  ),
                ),
                // Lebar dibatasi supaya judul terpecah dua baris seperti desain.
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: Text(
                      _isEdit ? 'Ubah Pendaftaran' : 'Formulir Pendaftaran',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.textOnButton,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _LabeledField(
                  label: 'Nama',
                  child: _whiteField(
                    controller: _nameController,
                    validator: Validators.name,
                    hint: 'Masukkan nama lengkap',
                    capitalization: TextCapitalization.words,
                  ),
                ),
                _LabeledField(
                  label: 'NIM',
                  child: _whiteField(
                    controller: _nimController,
                    validator: Validators.nim,
                    hint: 'Contoh : 2411522010',
                    keyboard: TextInputType.number,
                  ),
                ),
                // Tidak ada di gambar desain, tetapi wajib menurut kontrak API
                // (prodi disimpan per pendaftaran).
                _LabeledField(
                  label: 'Program Studi',
                  child: _whiteField(
                    controller: _prodiController,
                    validator: Validators.prodi,
                    hint: 'Contoh : Sistem Informasi',
                    capitalization: TextCapitalization.words,
                  ),
                ),
                _LabeledField(
                  label: 'No.WhatsApp',
                  child: _whiteField(
                    controller: _whatsappController,
                    validator: Validators.whatsapp,
                    hint: 'Contoh : 081234567890',
                    keyboard: TextInputType.phone,
                  ),
                ),
                _LabeledField(
                  label: 'Apa Motivasi kamu ingin bergabung?',
                  child: _whiteField(
                    controller: _motivationController,
                    validator: Validators.motivation,
                    hint: 'Ceritakan alasanmu, minimal 20 karakter',
                    multiline: true,
                  ),
                ),
                for (final slot in _slots)
                  _LabeledField(
                    label: slot.isRequired
                        ? slot.label
                        : '${slot.label} (opsional)',
                    child: _buildFileSlot(slot),
                  ),
                const SizedBox(height: 10),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.oprecConfirmButton,
                    foregroundColor: AppColors.textOnButton,
                    disabledBackgroundColor: AppColors.oprecConfirmButton
                        .withValues(alpha: 0.45),
                    disabledForegroundColor: AppColors.textOnButton
                        .withValues(alpha: 0.75),
                    minimumSize: const Size.fromHeight(52),
                    shape: const StadiumBorder(),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                  onPressed: (_isFormValid && !_isSubmitting) ? _submit : null,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.textOnButton,
                          ),
                        )
                      : Text(_isEdit ? 'SIMPAN PERUBAHAN' : 'KONFIRMASI'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Kotak isian putih bersudut bulat penuh (desain), atau kotak besar untuk
  /// motivasi. Pesan validasi berwarna terang supaya terbaca di latar hijau.
  Widget _whiteField({
    required TextEditingController controller,
    required String? Function(String?) validator,
    required String hint,
    TextInputType? keyboard,
    TextCapitalization capitalization = TextCapitalization.none,
    bool multiline = false,
  }) {
    final radius = BorderRadius.circular(multiline ? 18 : 30);
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: color, width: width),
        );

    return TextFormField(
      controller: controller,
      keyboardType: multiline ? TextInputType.multiline : keyboard,
      textCapitalization: capitalization,
      minLines: multiline ? 3 : 1,
      maxLines: multiline ? 6 : 1,
      maxLength: multiline ? 1000 : null,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: validator,
      style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
      cursorColor: AppColors.brandGreen,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(
          fontSize: 13,
          color: AppColors.textPlaceholder,
        ),
        isDense: true,
        filled: true,
        fillColor: AppColors.surfaceCard,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 11,
        ),
        border: border(AppColors.borderSubtle),
        enabledBorder: border(AppColors.borderSubtle),
        focusedBorder: border(AppColors.textOnButton, 2),
        errorBorder: border(AppColors.oprecErrorOnGreen, 1.5),
        focusedErrorBorder: border(AppColors.oprecErrorOnGreen, 2),
        errorStyle: const TextStyle(
          color: AppColors.oprecErrorOnGreen,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        errorMaxLines: 2,
        counterStyle: TextStyle(
          color: AppColors.textOnButton.withValues(alpha: 0.8),
          fontSize: 11,
        ),
      ),
    );
  }

  /// Satu slot unggah berkas (fitur device: file picker dan kamera).
  Widget _buildFileSlot(RequiredFile slot) {
    return FormField<void>(
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (_) => _validateSlot(slot),
      builder: (field) => _FileSlotCard(
        accept: slot.accept,
        picked: _picked[slot.id],
        existingName: _existing[slot.id]?.name,
        // Pesan "wajib" baru tampil setelah user mencoba mengirim.
        errorText: field.errorText,
        onPickFile: () => _pickFromFiles(slot, field),
        onCamera: slot.accept.allowsCamera
            ? () => _pickFromCamera(slot, field)
            : null,
        // Slot wajib cukup diganti dengan memilih ulang; desain tidak punya
        // tombol hapus, jadi tombol ini hanya untuk slot opsional.
        onRemove: slot.isRequired ? null : () => _removeFile(slot, field),
      ),
    );
  }
}

// =====================================================================
// Widget-widget kecil penyusun form
// =====================================================================

/// Label putih tebal di atas field, sesuai desain.
class _LabeledField extends StatelessWidget {
  final String label;
  final Widget child;
  const _LabeledField({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textOnButton,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

/// Kartu slot berkas: thumbnail, nama + status, tombol kamera, Pilih File.
class _FileSlotCard extends StatelessWidget {
  final FileAccept accept;
  final _PickedFile? picked;

  /// Nama berkas yang sudah terkirim (mode ubah); dipakai bila belum diganti.
  final String? existingName;
  final String? errorText;
  final VoidCallback onPickFile;
  final VoidCallback? onCamera;
  final VoidCallback? onRemove;

  const _FileSlotCard({
    required this.accept,
    required this.picked,
    this.existingName,
    required this.errorText,
    required this.onPickFile,
    required this.onCamera,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final error = errorText ?? picked?.error;
    final (statusText, statusColor) = error != null
        ? ('Eror! $error', AppColors.error)
        : picked != null
        ? ('Berhasil dilampirkan!', AppColors.brandGreen)
        : existingName != null
        ? ('Sudah terunggah. Pilih lagi untuk mengganti.', AppColors.brandGreen)
        : ('Format ${accept.label}, maks 2 MB', AppColors.textPlaceholder);

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.oprecFileCard,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          _Thumbnail(picked: picked),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  picked?.file.name ?? existingName ?? 'Belum ada berkas',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  statusText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ],
            ),
          ),
          if (picked != null && onRemove != null)
            IconButton(
              icon: const Icon(Icons.close, size: 20),
              tooltip: 'Hapus berkas',
              visualDensity: VisualDensity.compact,
              onPressed: onRemove,
            ),
          if (onCamera != null) ...[
            IconButton(
              icon: const Icon(Icons.camera_alt_outlined),
              tooltip: 'Ambil foto',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.oprecCameraButton,
                foregroundColor: AppColors.textPrimary,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
                minimumSize: const Size(46, 46),
              ),
              onPressed: onCamera,
            ),
            const SizedBox(width: 8),
          ],
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.brandGreen,
              foregroundColor: AppColors.textOnButton,
              minimumSize: const Size(0, 46),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
              textStyle: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            onPressed: onPickFile,
            icon: const Icon(Icons.upload, size: 20),
            label: const Text('Pilih File'),
          ),
        ],
      ),
    );
  }
}

/// Pratinjau gambar terpilih; ikon untuk PDF atau slot kosong.
class _Thumbnail extends StatelessWidget {
  final _PickedFile? picked;
  const _Thumbnail({required this.picked});

  @override
  Widget build(BuildContext context) {
    final preview = picked?.preview;
    final icon = picked == null
        ? Icons.insert_drive_file_outlined
        : Icons.picture_as_pdf_outlined;

    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 52,
        height: 52,
        color: AppColors.surfaceCard,
        child: preview != null
            ? Image.memory(preview, fit: BoxFit.cover)
            : Icon(icon, color: AppColors.iconMuted),
      ),
    );
  }
}
