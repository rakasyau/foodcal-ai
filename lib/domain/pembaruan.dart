import '../core/formatter.dart';

class VersiSemver implements Comparable<VersiSemver> {
  const VersiSemver({
    required this.major,
    required this.minor,
    required this.patch,
    this.build,
    required this.teksAsli,
  });

  final int major;
  final int minor;
  final int patch;
  final int? build;
  final String teksAsli;

  String get label => '$major.$minor.$patch';

  static VersiSemver? cobaUrai(String teks) {
    var bersih = teks.trim();
    if (bersih.isEmpty) return null;
    if (bersih.startsWith('v') || bersih.startsWith('V')) {
      bersih = bersih.substring(1).trim();
    }
    if (bersih.isEmpty) return null;

    int? nomorBuild;
    final indeksTambah = bersih.indexOf('+');
    if (indeksTambah != -1) {
      final bagianBuild = bersih.substring(indeksTambah + 1).trim();
      nomorBuild = int.tryParse(bagianBuild);
      bersih = bersih.substring(0, indeksTambah);
    }

    final indeksMinus = bersih.indexOf('-');
    if (indeksMinus != -1) {
      bersih = bersih.substring(0, indeksMinus);
    }

    final bagian = bersih.split('.');
    if (bagian.length < 2 || bagian.length > 3) return null;

    final major = int.tryParse(bagian[0]);
    final minor = int.tryParse(bagian[1]);
    final patch = bagian.length == 3 ? int.tryParse(bagian[2]) : 0;
    if (major == null || minor == null || patch == null) return null;
    if (major < 0 || minor < 0 || patch < 0) return null;

    return VersiSemver(
      major: major,
      minor: minor,
      patch: patch,
      build: nomorBuild,
      teksAsli: teks.trim(),
    );
  }

  bool lebihBaruDari(VersiSemver lain) => compareTo(lain) > 0;

  @override
  int compareTo(VersiSemver other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    if (build != null && other.build != null) {
      return build!.compareTo(other.build!);
    }
    return 0;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is VersiSemver &&
            major == other.major &&
            minor == other.minor &&
            patch == other.patch &&
            build == other.build);
  }

  @override
  int get hashCode => Object.hash(major, minor, patch, build);
}

class InfoAplikasi {
  const InfoAplikasi({
    required this.versionName,
    required this.versionCode,
    required this.supportedAbis,
  });

  final String versionName;
  final int versionCode;
  final List<String> supportedAbis;
}

class AsetRilis {
  const AsetRilis({
    required this.nama,
    required this.urlUnduh,
    required this.ukuranBytes,
  });

  final String nama;
  final String urlUnduh;
  final int ukuranBytes;
}

class InfoRilis {
  const InfoRilis({
    required this.tag,
    required this.versi,
    required this.namaRilis,
    required this.catatan,
    required this.urlHalaman,
    required this.asetApk,
    this.diterbitkanPada,
  });

  final String tag;
  final VersiSemver versi;
  final String namaRilis;
  final String catatan;
  final String urlHalaman;
  final AsetRilis asetApk;
  final DateTime? diterbitkanPada;
}

enum TahapPembaruan {
  diam,
  memeriksa,
  terbaru,
  tersedia,
  mengunduh,
  menungguIzin,
  siapPasang,
  gagal,
}

enum HasilPasangApk { diluncurkan, perluIzin, gagal }

class StatusPembaruan {
  const StatusPembaruan({
    this.tahap = TahapPembaruan.diam,
    this.infoAplikasi,
    this.rilisTersedia,
    this.progresUnduh,
    this.bytesDiterima = 0,
    this.bytesTotal = 0,
    this.pathApkTerunduh,
    this.pesanGalat,
    this.bannerDitutup = false,
    this.dialogSudahDitampilkan = false,
    this.pemeriksaanManual = false,
  });

  final TahapPembaruan tahap;
  final InfoAplikasi? infoAplikasi;
  final InfoRilis? rilisTersedia;
  final double? progresUnduh;
  final int bytesDiterima;
  final int bytesTotal;
  final String? pathApkTerunduh;
  final String? pesanGalat;
  final bool bannerDitutup;
  final bool dialogSudahDitampilkan;
  final bool pemeriksaanManual;

  bool get adaPembaruan =>
      rilisTersedia != null &&
      (tahap == TahapPembaruan.tersedia ||
          tahap == TahapPembaruan.mengunduh ||
          tahap == TahapPembaruan.menungguIzin ||
          tahap == TahapPembaruan.siapPasang ||
          (tahap == TahapPembaruan.gagal && rilisTersedia != null));

  StatusPembaruan salinDengan({
    TahapPembaruan? tahap,
    InfoAplikasi? infoAplikasi,
    InfoRilis? rilisTersedia,
    bool hapusRilisTersedia = false,
    double? progresUnduh,
    bool hapusProgresUnduh = false,
    int? bytesDiterima,
    int? bytesTotal,
    String? pathApkTerunduh,
    bool hapusPathApkTerunduh = false,
    String? pesanGalat,
    bool hapusPesanGalat = false,
    bool? bannerDitutup,
    bool? dialogSudahDitampilkan,
    bool? pemeriksaanManual,
  }) {
    return StatusPembaruan(
      tahap: tahap ?? this.tahap,
      infoAplikasi: infoAplikasi ?? this.infoAplikasi,
      rilisTersedia: hapusRilisTersedia
          ? null
          : (rilisTersedia ?? this.rilisTersedia),
      progresUnduh: hapusProgresUnduh
          ? null
          : (progresUnduh ?? this.progresUnduh),
      bytesDiterima: bytesDiterima ?? this.bytesDiterima,
      bytesTotal: bytesTotal ?? this.bytesTotal,
      pathApkTerunduh: hapusPathApkTerunduh
          ? null
          : (pathApkTerunduh ?? this.pathApkTerunduh),
      pesanGalat: hapusPesanGalat ? null : (pesanGalat ?? this.pesanGalat),
      bannerDitutup: bannerDitutup ?? this.bannerDitutup,
      dialogSudahDitampilkan:
          dialogSudahDitampilkan ?? this.dialogSudahDitampilkan,
      pemeriksaanManual: pemeriksaanManual ?? this.pemeriksaanManual,
    );
  }
}

String formatUkuranBerkas(int bytes) {
  if (bytes <= 0) return '0 B';
  const kb = 1024.0;
  const mb = 1024.0 * 1024.0;
  if (bytes < kb) return '$bytes B';
  if (bytes < mb) {
    final nilai = (bytes / kb).round();
    return '$nilai KB';
  }
  return '${formatDesimal(bytes / mb, desimal: 1)} MB';
}
