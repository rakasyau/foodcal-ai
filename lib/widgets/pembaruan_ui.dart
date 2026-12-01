import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/pembaruan_provider.dart';
import '../app/theme.dart';
import '../domain/pembaruan.dart';
import '../services/pembaruan_service.dart';
import 'ikon_svg.dart';
import 'tombol.dart';

Future<void> tampilkanSheetPembaruan(BuildContext context) {
  final c = context.warna;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: c.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.besar),
      ),
    ),
    builder: (_) => const SheetPembaruan(),
  );
}

class BannerPembaruan extends ConsumerWidget {
  const BannerPembaruan({super.key, required this.status});

  final StatusPembaruan status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rilis = status.rilisTersedia;
    if (rilis == null) return const SizedBox.shrink();

    final c = context.warna;
    final sedangMengunduh = status.tahap == TahapPembaruan.mengunduh;
    final progres = status.progresUnduh;
    final persenTeks = progres != null
        ? '${(progres * 100).round().clamp(0, 100)}%'
        : '';

    final String judul;
    final String subjudul;
    final String labelTombol;
    switch (status.tahap) {
      case TahapPembaruan.mengunduh:
        judul = persenTeks.isEmpty
            ? 'Mengunduh pembaruan...'
            : 'Mengunduh pembaruan · $persenTeks';
        subjudul = status.bytesTotal > 0
            ? '${formatUkuranBerkas(status.bytesDiterima)} / ${formatUkuranBerkas(status.bytesTotal)}'
            : 'Menyiapkan berkas pemasangan';
        labelTombol = 'Lihat';
      case TahapPembaruan.menungguIzin:
        judul = 'Izin pemasangan diperlukan';
        subjudul = 'Aktifkan izin sumber aplikasi lalu lanjutkan pasang.';
        labelTombol = 'Lanjutkan';
      case TahapPembaruan.siapPasang:
        judul = 'Pembaruan siap dipasang';
        subjudul = 'Ketuk pasang untuk memperbarui ke v${rilis.versi.label}.';
        labelTombol = 'Pasang';
      default:
        judul = 'Pembaruan aplikasi tersedia';
        subjudul = 'Pasang langsung dari aplikasi tanpa unduh ulang dari GitHub.';
        labelTombol = 'Perbarui';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppRadius.besar),
        border: Border.all(color: c.accent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: c.accent,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  'Update v${rilis.versi.label}',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: c.onAccent,
                  ),
                ),
              ),
              const Spacer(),
              if (!sedangMengunduh)
                Semantics(
                  button: true,
                  label: 'Tutup notifikasi pembaruan',
                  child: InkResponse(
                    onTap: () =>
                        ref.read(pembaruanProvider.notifier).tutupBanner(),
                    radius: 18,
                    child: SizedBox(
                      width: 32,
                      height: 32,
                      child: Icon(Icons.close, size: 18, color: c.inkSoft),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      judul,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subjudul,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12,
                        color: c.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: () => tampilkanSheetPembaruan(context),
                style: FilledButton.styleFrom(
                  backgroundColor: c.accent,
                  foregroundColor: c.onAccent,
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  textStyle: const TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                child: Text(labelTombol),
              ),
            ],
          ),
          if (sedangMengunduh) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: progres,
                minHeight: 6,
                backgroundColor: c.surfaceAlt,
                valueColor: AlwaysStoppedAnimation<Color>(c.accent),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class SheetPembaruan extends ConsumerWidget {
  const SheetPembaruan({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.warna;
    final status = ref.watch(pembaruanProvider);
    final rilis = status.rilisTersedia;
    if (rilis == null) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Aplikasi sudah menggunakan versi terbaru.',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 14,
                color: c.ink,
              ),
            ),
            const SizedBox(height: 16),
            TombolUtama(
              label: 'Tutup',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      );
    }

    final versiLokal =
        status.infoAplikasi?.versionName ?? versiBawaanAplikasi;
    final ukuran = rilis.asetApk.ukuranBytes > 0
        ? ' · ${formatUkuranBerkas(rilis.asetApk.ukuranBytes)}'
        : '';
    final catatan = rilis.catatan.trim().isEmpty
        ? 'Perbaikan stabilitas dan peningkatan kinerja FoodCal AI.'
        : rilis.catatan.trim();

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppJarak.halaman,
        12,
        AppJarak.halaman,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: c.line,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                const LogoFoodCal(ukuran: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pembaruan tersedia',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: c.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'v$versiLokal → v${rilis.versi.label}$ukuran',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 12,
                          color: c.inkSoft,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadius.kecil),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: SingleChildScrollView(
                  child: Text(
                    catatan,
                    style: TextStyle(
                      fontFamily: 'Poppins',
                      fontSize: 13,
                      height: 1.5,
                      color: c.ink,
                    ),
                  ),
                ),
              ),
            ),
            if (status.pesanGalat != null) ...[
              const SizedBox(height: 12),
              Text(
                status.pesanGalat!,
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  color: c.accent,
                ),
              ),
            ],
            const SizedBox(height: 18),
            _AreaAksiSheet(status: status),
          ],
        ),
      ),
    );
  }
}

class _AreaAksiSheet extends ConsumerWidget {
  const _AreaAksiSheet({required this.status});

  final StatusPembaruan status;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.warna;
    final notifier = ref.read(pembaruanProvider.notifier);

    switch (status.tahap) {
      case TahapPembaruan.mengunduh:
        final progres = status.progresUnduh;
        final persen = progres != null
            ? '${(progres * 100).round().clamp(0, 100)}%'
            : '';
        final teksUkuran = status.bytesTotal > 0
            ? '${formatUkuranBerkas(status.bytesDiterima)} / ${formatUkuranBerkas(status.bytesTotal)}'
            : formatUkuranBerkas(status.bytesDiterima);

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Mengunduh pembaruan...',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: c.ink,
                  ),
                ),
                Text(
                  persen.isEmpty ? teksUkuran : '$persen · $teksUkuran',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.inkSoft,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: LinearProgressIndicator(
                value: progres,
                minHeight: 8,
                backgroundColor: c.surfaceAlt,
                valueColor: AlwaysStoppedAnimation<Color>(c.accent),
              ),
            ),
            const SizedBox(height: 16),
            TombolSekunder(
              label: 'Batalkan Unduhan',
              onPressed: notifier.batalkanUnduh,
            ),
          ],
        );

      case TahapPembaruan.menungguIzin:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadius.kecil),
                border: Border.all(color: c.line),
              ),
              child: Text(
                'Izinkan FoodCal AI memasang pembaruan dari pengaturan ponsel, lalu ketuk Pasang Sekarang.',
                style: TextStyle(
                  fontFamily: 'Poppins',
                  fontSize: 12,
                  height: 1.5,
                  color: c.inkSoft,
                ),
              ),
            ),
            const SizedBox(height: 14),
            TombolUtama(
              label: 'Buka Izin Pemasangan',
              aksen: true,
              ikon: Icons.verified_user_outlined,
              onPressed: notifier.bukaPengaturanIzin,
            ),
            const SizedBox(height: 10),
            TombolSekunder(
              label: 'Pasang Sekarang',
              onPressed: notifier.pasangSekarang,
            ),
          ],
        );

      case TahapPembaruan.siapPasang:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pemasang sistem siap dibuka untuk menyelesaikan pembaruan.',
              style: TextStyle(
                fontFamily: 'Poppins',
                fontSize: 12,
                color: c.inkSoft,
              ),
            ),
            const SizedBox(height: 14),
            TombolUtama(
              label: 'Pasang Sekarang',
              aksen: true,
              ikon: Icons.install_mobile_outlined,
              onPressed: notifier.pasangSekarang,
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Tutup'),
            ),
          ],
        );

      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TombolUtama(
              label: 'Perbarui Sekarang',
              aksen: true,
              ikon: Icons.system_update_outlined,
              onPressed: notifier.mulaiUnduhDanPasang,
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Nanti'),
            ),
          ],
        );
    }
  }
}
