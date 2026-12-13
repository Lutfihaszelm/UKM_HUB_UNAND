import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:ukm_hub/config/oprec_providers.dart';
import 'package:ukm_hub/domain/models/oprec_post.dart';
import 'package:ukm_hub/domain/models/registration.dart';
import 'package:ukm_hub/ui/core/themes/app_colors.dart';
import 'package:ukm_hub/ui/core/widgets/app_card.dart';
import 'package:ukm_hub/ui/core/widgets/state_views.dart';
import 'package:ukm_hub/ui/core/widgets/ukm_logo.dart';
import 'package:ukm_hub/ui/oprec/view_models/oprec_list_view_model.dart';
import 'package:ukm_hub/ui/oprec/widgets/oprec_offline_banner.dart';
import 'package:ukm_hub/ui/oprec/view_models/registration_view_models.dart';
import 'package:ukm_hub/ui/oprec/widgets/oprec_form_screen.dart';
import 'package:ukm_hub/ui/oprec/widgets/registration_status_chip.dart';
import 'package:ukm_hub/utils/formatters.dart';

/// Detail satu pendaftaran: status, garis waktu riwayat, data yang dikirim,
/// berkas, serta tombol Ubah dan Batalkan (hanya saat [Registration.canModify]).
/// View dari [RegistrationDetailViewModel].
class RegistrationDetailScreen extends ConsumerStatefulWidget {
  final String registrationId;

  const RegistrationDetailScreen({super.key, required this.registrationId});

  @override
  ConsumerState<RegistrationDetailScreen> createState() =>
      _RegistrationDetailScreenState();
}

class _RegistrationDetailScreenState
    extends ConsumerState<RegistrationDetailScreen> {
  /// Sedang membatalkan / menyiapkan form edit; tombol aksi dimatikan.
  bool _busy = false;

  RegistrationDetailViewModel get _viewModel =>
      ref.read(registrationDetailProvider(widget.registrationId).notifier);

  void _showMessage(String text, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          backgroundColor: isError ? AppColors.error : null,
        ),
      );
  }

  Future<void> _confirmCancel(Registration registration) async {
    final ukm = registration.post?.ukmName ?? 'open recruitment ini';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Batalkan pendaftaran?'),
        content: Text(
          'Pendaftaranmu di $ukm akan dibatalkan. Datanya tetap tersimpan '
          'sebagai riwayat, dan kamu boleh mendaftar lagi selama oprec '
          'masih dibuka.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Ya, Batalkan'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await _viewModel.cancel();
      _showMessage('Pendaftaran dibatalkan.');
    } catch (error) {
      _showMessage(oprecErrorMessage(error), isError: true);
      // Status mungkin sudah diubah admin; tampilkan yang terbaru.
      await _viewModel.refresh();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openEdit(Registration registration) async {
    setState(() => _busy = true);
    final OprecPost post;
    try {
      post = await _viewModel.loadPostForEdit();
    } catch (error) {
      _showMessage(oprecErrorMessage(error), isError: true);
      return;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted) return;

    final theme = Theme.of(context); // bawa tema oprec ke halaman form
    final updated = await Navigator.push<Registration>(
      context,
      MaterialPageRoute(
        builder: (_) => Theme(
          data: theme,
          child: OprecFormScreen(
            post: post,
            repository: ref.read(oprecRepositoryProvider),
            initial: registration,
          ),
        ),
      ),
    );
    if (updated == null || !mounted) return;

    await _viewModel.applyUpdate();
    _showMessage('Perubahan pendaftaran disimpan.');
  }

  @override
  Widget build(BuildContext context) {
    final provider = registrationDetailProvider(widget.registrationId);
    final detail = ref.watch(provider);
    final registration = detail.hasValue ? detail.requireValue : null;

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Pendaftaran')),
      body: detail.when(
        loading: () => const LoadingView(message: 'Memuat pendaftaran...'),
        error: (error, _) => ErrorView(
          message: oprecErrorMessage(error),
          onRetry: () => ref.invalidate(provider),
        ),
        data: (r) => RefreshIndicator(
          onRefresh: _viewModel.refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              const OprecOfflineBanner(margin: EdgeInsets.only(bottom: 16)),
              _SummaryCard(registration: r),
              const SizedBox(height: 16),
              _Section(
                title: 'Riwayat Status',
                child: _Timeline(history: r.history),
              ),
              const SizedBox(height: 16),
              _Section(
                title: 'Data Pendaftaran',
                child: _DataList(registration: r),
              ),
              if (r.files.isNotEmpty) ...[
                const SizedBox(height: 16),
                _Section(
                  title: 'Berkas',
                  child: Column(
                    children: [
                      for (final file in r.files) _FileTile(file: file),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: registration != null && registration.canModify
          ? _ActionBar(
              busy: _busy,
              onCancel: () => _confirmCancel(registration),
              onEdit: () => _openEdit(registration),
            )
          : null,
    );
  }
}

// =====================================================================
// Widget penyusun halaman
// =====================================================================

/// Kalimat penjelas untuk tiap status.
String _statusMessage(RegistrationStatus status) => switch (status) {
  RegistrationStatus.menunggu =>
    'Pendaftaranmu sudah terkirim dan menunggu diperiksa pengurus UKM.',
  RegistrationStatus.seleksi => 'Berkasmu sedang diseleksi pengurus UKM.',
  RegistrationStatus.wawancara =>
    'Kamu lolos ke tahap wawancara. Pantau WhatsApp untuk jadwalnya.',
  RegistrationStatus.diterima => 'Selamat! Kamu diterima.',
  RegistrationStatus.ditolak =>
    'Maaf, kamu belum lolos kali ini. Tetap semangat!',
  RegistrationStatus.dibatalkan =>
    'Pendaftaran ini sudah dibatalkan. Kamu boleh mendaftar lagi selama '
        'oprec masih dibuka.',
};

/// Kenapa tombol Ubah/Batalkan ada atau tidak ada.
String? _modifyMessage(Registration r) {
  final close = r.post?.closeAt;
  if (r.canModify) {
    return close == null
        ? 'Kamu masih bisa mengubah atau membatalkan pendaftaran ini.'
        : 'Kamu masih bisa mengubah atau membatalkan pendaftaran ini sampai '
              '${formatLongDate(close.toLocal())}.';
  }
  if (r.status == RegistrationStatus.menunggu) {
    return 'Oprec sudah ditutup, jadi pendaftaran tidak bisa diubah lagi.';
  }
  if (r.status != RegistrationStatus.dibatalkan) {
    return 'Pendaftaran yang sudah diproses tidak bisa diubah atau dibatalkan.';
  }
  return null;
}

class _SummaryCard extends StatelessWidget {
  final Registration registration;
  const _SummaryCard({required this.registration});

  @override
  Widget build(BuildContext context) {
    final post = registration.post;
    final modifyMessage = _modifyMessage(registration);

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UkmLogo(assetPath: post?.logoUrl, size: 52),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      post?.ukmName ?? 'Open Recruitment',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: AppColors.brandGreen,
                      ),
                    ),
                    if (post != null)
                      Text(
                        post.title,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          RegistrationStatusChip(status: registration.status, large: true),
          const SizedBox(height: 8),
          Text(
            _statusMessage(registration.status),
            style: const TextStyle(fontSize: 13, color: AppColors.textLabel),
          ),
          const Divider(height: 24),
          _InfoRow(
            icon: Icons.send_outlined,
            text: 'Dikirim ${formatDateTime(registration.createdAt)}',
          ),
          if (post != null)
            _InfoRow(
              icon: Icons.event_outlined,
              text: 'Oprec ditutup ${formatLongDate(post.closeAt.toLocal())}',
            ),
          if (modifyMessage != null) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.brandBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                modifyMessage,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.iconMuted),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu putih berjudul.
class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// Garis waktu riwayat status, terbaru di atas.
class _Timeline extends StatelessWidget {
  final List<StatusChange> history;
  const _Timeline({required this.history});

  @override
  Widget build(BuildContext context) {
    if (history.isEmpty) {
      return const Text(
        'Riwayat status belum tersedia.',
        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
      );
    }
    final items = history.reversed.toList();

    return Column(
      children: [
        for (var i = 0; i < items.length; i++)
          _TimelineItem(
            change: items[i],
            isCurrent: i == 0,
            isLast: i == items.length - 1,
          ),
      ],
    );
  }
}

class _TimelineItem extends StatelessWidget {
  final StatusChange change;
  final bool isCurrent;
  final bool isLast;

  const _TimelineItem({
    required this.change,
    required this.isCurrent,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final color = isCurrent
        ? registrationStatusColor(change.toStatus)
        : AppColors.textPlaceholder;
    final actor = change.changedBy == 'admin'
        ? 'oleh pengurus UKM'
        : 'oleh kamu';
    final note = change.note?.trim();

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 20,
            child: Column(
              children: [
                const SizedBox(height: 3),
                Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 2),
                      color: AppColors.borderSubtle,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    change.toStatus.label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
                      color: isCurrent ? color : AppColors.textLabel,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatDateTime(change.changedAt)} · $actor',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textFooter,
                    ),
                  ),
                  if (note != null && note.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceInput,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        note,
                        style: const TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Data yang dikirim di form.
class _DataList extends StatelessWidget {
  final Registration registration;
  const _DataList({required this.registration});

  @override
  Widget build(BuildContext context) {
    final r = registration;
    final rows = [
      ('Nama', r.name),
      ('NIM', r.nim),
      ('Program Studi', r.prodi),
      ('WhatsApp', r.whatsapp),
      ('Motivasi', r.motivation),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textFooter,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _FileTile extends StatelessWidget {
  final RegistrationFile file;
  const _FileTile({required this.file});

  @override
  Widget build(BuildContext context) {
    final isPdf = file.mime == 'application/pdf';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.oprecFileCard,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isPdf ? Icons.picture_as_pdf_outlined : Icons.image_outlined,
              color: AppColors.brandGreen,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  '${file.name} · ${formatFileSize(file.sizeBytes)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textFooter,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Tombol Batalkan + Ubah Data di bawah layar.
class _ActionBar extends StatelessWidget {
  final bool busy;
  final VoidCallback onCancel;
  final VoidCallback onEdit;

  const _ActionBar({
    required this.busy,
    required this.onCancel,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceCard,
      elevation: 8,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                    minimumSize: const Size.fromHeight(48),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: busy ? null : onCancel,
                  child: const Text('Batalkan'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.brandGreen,
                    minimumSize: const Size.fromHeight(48),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: busy ? null : onEdit,
                  child: busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Ubah Data'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
