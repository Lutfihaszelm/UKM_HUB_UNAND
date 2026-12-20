import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';
import 'package:ukm_hub/ui/oprec/view_models/oprec_form_view_model.dart';
import 'package:ukm_hub/utils/validators.dart';

class OprecFormScreen extends ConsumerStatefulWidget {
  final OprecPost post;
  final Registration? initial;

  const OprecFormScreen({super.key, required this.post, this.initial});

  @override
  ConsumerState<OprecFormScreen> createState() => _OprecFormScreenState();
}

class _OprecFormScreenState extends ConsumerState<OprecFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _nimController = TextEditingController();
  final _prodiController = TextEditingController();
  final _whatsappController = TextEditingController();
  final _motivationController = TextEditingController();
  final _imagePicker = ImagePicker();

  late final _provider = oprecFormProvider((
    post: widget.post,
    initial: widget.initial,
  ));

  OprecFormViewModel get _viewModel => ref.read(_provider.notifier);

  OprecFormFields get _fields => (
    name: _nameController.text,
    nim: _nimController.text,
    prodi: _prodiController.text,
    whatsapp: _whatsappController.text,
    motivation: _motivationController.text,
  );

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

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    _prodiController.dispose();
    _whatsappController.dispose();
    _motivationController.dispose();
    super.dispose();
  }

  Future<void> _pickFromFiles(
    RequiredFile slot,
    FormFieldState<void> field,
  ) async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: slot.accept.extensions,
    );
    if (file == null) return;
    await _attach(slot, field, file.xFile);
  }

  Future<void> _pickFromCamera(
    RequiredFile slot,
    FormFieldState<void> field,
  ) async {
    try {
      final photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (photo == null) return;
      await _attach(slot, field, photo);
    } on PlatformException {
      _showMessage(
        'Kamera tidak bisa dibuka. Periksa izin kamera.',
        isError: true,
      );
    }
  }

  Future<void> _attach(
    RequiredFile slot,
    FormFieldState<void> field,
    XFile file,
  ) async {
    await _viewModel.attachFile(slot, file);
    if (mounted) field.didChange(null);
  }

  void _removeFile(RequiredFile slot, FormFieldState<void> field) {
    _viewModel.removeFile(slot);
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
    if (!_formKey.currentState!.validate()) return;
    final result = await _viewModel.submit(_fields);
    if (!mounted) return;
    switch (result) {
      case OprecSubmitted(:final registration):
        Navigator.pop(context, registration);
      case OprecSubmitRejected(:final message, :final isError):
        _showMessage(message, isError: isError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_provider);
    final viewModel = _viewModel;
    final isEdit = viewModel.isEdit;

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(gradient: AppColors.oprecFormGradient),
        child: SafeArea(
          child: Form(
            key: _formKey,
            onChanged: () => setState(() {}),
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
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 220),
                    child: Text(
                      isEdit ? 'Ubah Pendaftaran' : 'Formulir Pendaftaran',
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
                for (final slot in viewModel.slots)
                  _LabeledField(
                    label: slot.isRequired
                        ? slot.label
                        : '${slot.label} (opsional)',
                    child: _buildFileSlot(slot, state),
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
                  onPressed: viewModel.canSubmit(_fields) ? _submit : null,
                  child: state.isSubmitting
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.textOnButton,
                          ),
                        )
                      : Text(isEdit ? 'SIMPAN PERUBAHAN' : 'KONFIRMASI'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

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

  Widget _buildFileSlot(RequiredFile slot, OprecFormState state) {
    return FormField<void>(
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (_) => _viewModel.slotError(slot),
      builder: (field) => _FileSlotCard(
        accept: slot.accept,
        picked: state.picked[slot.id],
        existingName: _viewModel.existingFileName(slot.id),
        errorText: field.errorText,
        onPickFile: () => _pickFromFiles(slot, field),
        onCamera: slot.accept.allowsCamera
            ? () => _pickFromCamera(slot, field)
            : null,
        onRemove: slot.isRequired ? null : () => _removeFile(slot, field),
      ),
    );
  }
}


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

class _FileSlotCard extends StatelessWidget {
  final FileAccept accept;
  final PickedSlotFile? picked;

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

class _Thumbnail extends StatelessWidget {
  final PickedSlotFile? picked;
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
