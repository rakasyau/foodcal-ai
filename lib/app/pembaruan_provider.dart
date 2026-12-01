import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/pembaruan.dart';
import '../services/pembaruan_service.dart';

final pembaruanServiceProvider = Provider<PembaruanService>((ref) {
  return PembaruanService();
});

final pembaruanProvider =
    NotifierProvider<PembaruanNotifier, StatusPembaruan>(PembaruanNotifier.new);

class PembaruanNotifier extends Notifier<StatusPembaruan> {
  DateTime? _terakhirDicek;
  bool _dibatalkan = false;

  @override
  StatusPembaruan build() => const StatusPembaruan();

  Future<void> inisialisasiDanCekOtomatis() async {
    final service = ref.read(pembaruanServiceProvider);
    final info = await service.ambilInfoAplikasi();
    if (info == null) return;

    state = state.salinDengan(infoAplikasi: info);

    final sekarang = DateTime.now();
    if (_terakhirDicek != null &&
        sekarang.difference(_terakhirDicek!) < const Duration(minutes: 30)) {
      return;
    }
    if (state.tahap == TahapPembaruan.memeriksa ||
        state.tahap == TahapPembaruan.mengunduh) {
      return;
    }

    _terakhirDicek = sekarang;
    try {
      final rilis = await service.periksaRilisTerbaru(infoAplikasi: info);
      if (rilis == null) {
        unawaited(service.hapusCachePembaruan());
        state = state.salinDengan(
          tahap: TahapPembaruan.terbaru,
          hapusRilisTersedia: true,
          hapusPesanGalat: true,
          pemeriksaanManual: false,
        );
        return;
      }

      final versiSamaDenganSebelumnya =
          state.rilisTersedia?.versi == rilis.versi;
      state = state.salinDengan(
        tahap: TahapPembaruan.tersedia,
        rilisTersedia: rilis,
        hapusPesanGalat: true,
        pemeriksaanManual: false,
        bannerDitutup: versiSamaDenganSebelumnya ? state.bannerDitutup : false,
        dialogSudahDitampilkan: versiSamaDenganSebelumnya
            ? state.dialogSudahDitampilkan
            : false,
      );
    } catch (_) {
      return;
    }
  }

  Future<void> periksaManual() async {
    if (state.tahap == TahapPembaruan.memeriksa ||
        state.tahap == TahapPembaruan.mengunduh) {
      return;
    }

    final service = ref.read(pembaruanServiceProvider);
    state = state.salinDengan(
      tahap: TahapPembaruan.memeriksa,
      pemeriksaanManual: true,
      hapusPesanGalat: true,
    );

    final info =
        state.infoAplikasi ??
        await service.ambilInfoAplikasi() ??
        const InfoAplikasi(
          versionName: versiBawaanAplikasi,
          versionCode: kodeVersiBawaan,
          supportedAbis: ['arm64-v8a'],
        );

    state = state.salinDengan(infoAplikasi: info);
    _terakhirDicek = DateTime.now();

    try {
      final rilis = await service.periksaRilisTerbaru(infoAplikasi: info);
      if (rilis == null) {
        unawaited(service.hapusCachePembaruan());
        state = state.salinDengan(
          tahap: TahapPembaruan.terbaru,
          hapusRilisTersedia: true,
          hapusPesanGalat: true,
        );
        return;
      }

      state = state.salinDengan(
        tahap: TahapPembaruan.tersedia,
        rilisTersedia: rilis,
        bannerDitutup: false,
        hapusPesanGalat: true,
      );
    } catch (_) {
      state = state.salinDengan(
        tahap: TahapPembaruan.gagal,
        pesanGalat:
            'Tidak dapat memeriksa pembaruan. Pastikan koneksi internet aktif.',
      );
    }
  }

  Future<void> mulaiUnduhDanPasang() async {
    final rilis = state.rilisTersedia;
    if (rilis == null || state.tahap == TahapPembaruan.mengunduh) return;

    final service = ref.read(pembaruanServiceProvider);
    _dibatalkan = false;
    var persenTerakhir = -1;
    var bytesTerakhir = 0;

    state = state.salinDengan(
      tahap: TahapPembaruan.mengunduh,
      progresUnduh: 0,
      bytesDiterima: 0,
      bytesTotal: rilis.asetApk.ukuranBytes,
      hapusPesanGalat: true,
    );

    try {
      final pathApk = await service.unduhApk(
        rilis,
        onProgres: (diterima, total) {
          if (_dibatalkan) return;
          final progres = total > 0
              ? (diterima / total).clamp(0.0, 1.0)
              : null;
          final persen = progres != null ? (progres * 100).floor() : -1;
          final selisihBytes = diterima - bytesTerakhir;
          final perluPerbarui =
              persen != persenTerakhir ||
              selisihBytes >= 131072 ||
              (total > 0 && diterima >= total);
          if (!perluPerbarui) return;

          persenTerakhir = persen;
          bytesTerakhir = diterima;
          state = state.salinDengan(
            progresUnduh: progres,
            bytesDiterima: diterima,
            bytesTotal: total,
          );
        },
        dibatalkan: () => _dibatalkan,
      );

      state = state.salinDengan(
        pathApkTerunduh: pathApk,
        progresUnduh: 1.0,
        bytesDiterima: rilis.asetApk.ukuranBytes > 0
            ? rilis.asetApk.ukuranBytes
            : state.bytesDiterima,
      );
      await pasangSekarang();
    } on UnduhanDibatalkanException {
      state = state.salinDengan(
        tahap: TahapPembaruan.tersedia,
        hapusProgresUnduh: true,
        bytesDiterima: 0,
        hapusPesanGalat: true,
      );
    } catch (_) {
      state = state.salinDengan(
        tahap: TahapPembaruan.gagal,
        hapusProgresUnduh: true,
        pesanGalat:
            'Unduhan pembaruan gagal. Periksa koneksi internet lalu coba lagi.',
      );
    }
  }

  void batalkanUnduh() {
    if (state.tahap != TahapPembaruan.mengunduh) return;
    _dibatalkan = true;
  }

  Future<void> pasangSekarang() async {
    final path = state.pathApkTerunduh;
    if (path == null || path.isEmpty) {
      await mulaiUnduhDanPasang();
      return;
    }

    final service = ref.read(pembaruanServiceProvider);
    final hasil = await service.pasangApk(path);
    switch (hasil) {
      case HasilPasangApk.diluncurkan:
        state = state.salinDengan(
          tahap: TahapPembaruan.siapPasang,
          hapusPesanGalat: true,
        );
      case HasilPasangApk.perluIzin:
        state = state.salinDengan(
          tahap: TahapPembaruan.menungguIzin,
          hapusPesanGalat: true,
        );
      case HasilPasangApk.gagal:
        state = state.salinDengan(
          tahap: TahapPembaruan.gagal,
          pesanGalat: 'Gagal membuka pemasang aplikasi. Coba lagi.',
        );
    }
  }

  Future<void> bukaPengaturanIzin() async {
    final service = ref.read(pembaruanServiceProvider);
    final berhasil = await service.bukaIzinPasangApk();
    if (!berhasil) {
      state = state.salinDengan(
        pesanGalat:
            'Buka Pengaturan ponsel lalu izinkan pemasangan aplikasi dari FoodCal AI.',
      );
    }
  }

  Future<void> lanjutkanPasangSetelahResume() async {
    if (state.tahap != TahapPembaruan.menungguIzin ||
        state.pathApkTerunduh == null) {
      return;
    }
    final service = ref.read(pembaruanServiceProvider);
    final diizinkan = await service.cekIzinPasangApk();
    if (diizinkan) {
      await pasangSekarang();
    }
  }

  void tutupBanner() {
    state = state.salinDengan(bannerDitutup: true);
  }

  void tandaiDialogDitampilkan() {
    state = state.salinDengan(dialogSudahDitampilkan: true);
  }
}
