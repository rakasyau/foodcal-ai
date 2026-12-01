import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../domain/pembaruan.dart';

const String pemilikRepoPembaruan = 'rakasyau';
const String namaRepoPembaruan = 'foodcal-ai';
const String versiBawaanAplikasi = '1.8.0';
const int kodeVersiBawaan = 19;

class UnduhanDibatalkanException implements Exception {
  const UnduhanDibatalkanException();
}

abstract class PlatformPembaruan {
  Future<InfoAplikasi?> ambilInfoAplikasi();
  Future<bool> cekIzinPasangApk();
  Future<bool> bukaIzinPasangApk();
  Future<HasilPasangApk> pasangApk(String path);
  Future<void> hapusCachePembaruan();
}

class MethodChannelPlatformPembaruan implements PlatformPembaruan {
  const MethodChannelPlatformPembaruan();

  static const MethodChannel kanal = MethodChannel(
    'id.rakasyau.foodcal_ai/pembaruan',
  );

  @override
  Future<InfoAplikasi?> ambilInfoAplikasi() async {
    try {
      final peta = await kanal.invokeMapMethod<String, Object?>('infoAplikasi');
      if (peta == null) return null;
      final versionName =
          (peta['versionName'] as String?)?.trim() ?? versiBawaanAplikasi;
      final versionCode =
          (peta['versionCode'] as num?)?.toInt() ?? kodeVersiBawaan;
      final abisMentah = peta['supportedAbis'];
      final supportedAbis = abisMentah is List
          ? abisMentah.whereType<String>().toList()
          : const <String>[];
      return InfoAplikasi(
        versionName: versionName,
        versionCode: versionCode,
        supportedAbis: supportedAbis,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<bool> cekIzinPasangApk() async {
    try {
      return await kanal.invokeMethod<bool>('izinPasangApk') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<bool> bukaIzinPasangApk() async {
    try {
      return await kanal.invokeMethod<bool>('bukaIzinPasangApk') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<HasilPasangApk> pasangApk(String path) async {
    try {
      final hasil = await kanal.invokeMethod<String>(
        'pasangApk',
        <String, Object>{'path': path},
      );
      if (hasil == 'diluncurkan') return HasilPasangApk.diluncurkan;
      if (hasil == 'perlu_izin') return HasilPasangApk.perluIzin;
      return HasilPasangApk.gagal;
    } on MissingPluginException {
      return HasilPasangApk.gagal;
    } on PlatformException {
      return HasilPasangApk.gagal;
    }
  }

  @override
  Future<void> hapusCachePembaruan() async {
    try {
      await kanal.invokeMethod<void>('hapusCachePembaruan');
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }
}

AsetRilis? pilihAsetApk(
  List<AsetRilis> daftarAset,
  List<String> supportedAbis,
) {
  final daftarApk = daftarAset
      .where(
        (aset) =>
            aset.nama.toLowerCase().endsWith('.apk') &&
            aset.urlUnduh.trim().isNotEmpty,
      )
      .toList();
  if (daftarApk.isEmpty) return null;

  for (final abi in supportedAbis) {
    final abiKecil = abi.toLowerCase().trim();
    for (final aset in daftarApk) {
      if (_cocokAbi(aset.nama.toLowerCase(), abiKecil)) {
        return aset;
      }
    }
  }

  for (final aset in daftarApk) {
    final nama = aset.nama.toLowerCase();
    if (nama.contains('universal')) return aset;
  }

  for (final aset in daftarApk) {
    final nama = aset.nama.toLowerCase();
    final punyaTokenAbi =
        nama.contains('arm64') ||
        nama.contains('arm32') ||
        nama.contains('armeabi') ||
        nama.contains('armv7') ||
        nama.contains('x86') ||
        nama.contains('x64');
    if (!punyaTokenAbi) return aset;
  }

  return null;
}

bool _cocokAbi(String namaApkKecil, String abiKecil) {
  if (abiKecil == 'arm64-v8a') {
    return namaApkKecil.contains('arm64-v8a') || namaApkKecil.contains('arm64');
  }
  if (abiKecil == 'armeabi-v7a') {
    return namaApkKecil.contains('armeabi-v7a') ||
        namaApkKecil.contains('arm32') ||
        namaApkKecil.contains('armv7');
  }
  if (abiKecil == 'x86_64') {
    return namaApkKecil.contains('x86_64') || namaApkKecil.contains('x64');
  }
  if (abiKecil == 'x86') {
    return namaApkKecil.contains('x86') && !namaApkKecil.contains('x86_64');
  }
  return namaApkKecil.contains(abiKecil);
}

InfoRilis? uraiRilisGitHub(
  Map<String, dynamic> json,
  List<String> supportedAbis,
) {
  if (json['draft'] == true || json['prerelease'] == true) {
    return null;
  }

  final tag = (json['tag_name'] as String?)?.trim() ?? '';
  final versi = VersiSemver.cobaUrai(tag);
  if (versi == null) return null;

  final daftarAsetMentah = json['assets'];
  if (daftarAsetMentah is! List) return null;

  final daftarAset = <AsetRilis>[];
  for (final item in daftarAsetMentah) {
    if (item is! Map) continue;
    final nama = (item['name'] as String?)?.trim() ?? '';
    final url = (item['browser_download_url'] as String?)?.trim() ?? '';
    final ukuran = (item['size'] as num?)?.toInt() ?? 0;
    if (nama.isNotEmpty && url.isNotEmpty) {
      daftarAset.add(AsetRilis(nama: nama, urlUnduh: url, ukuranBytes: ukuran));
    }
  }

  final asetCocok = pilihAsetApk(daftarAset, supportedAbis);
  if (asetCocok == null) return null;

  final namaRilis = (json['name'] as String?)?.trim();
  final catatan = (json['body'] as String?)?.trim() ?? '';
  final urlHalaman = (json['html_url'] as String?)?.trim() ?? '';
  final terbitMentah = json['published_at'] as String?;

  return InfoRilis(
    tag: tag,
    versi: versi,
    namaRilis: (namaRilis == null || namaRilis.isEmpty) ? tag : namaRilis,
    catatan: catatan,
    urlHalaman: urlHalaman,
    asetApk: asetCocok,
    diterbitkanPada: terbitMentah != null
        ? DateTime.tryParse(terbitMentah)
        : null,
  );
}

class PembaruanService {
  PembaruanService({
    PlatformPembaruan? platform,
    Uri? uriRilisTerbaru,
    Future<Directory> Function()? direktoriCache,
    HttpClient Function()? pembuatHttpClient,
  }) : _platform = platform ?? const MethodChannelPlatformPembaruan(),
       _uriRilisTerbaru =
           uriRilisTerbaru ??
           Uri.parse(
             'https://api.github.com/repos/$pemilikRepoPembaruan/$namaRepoPembaruan/releases/latest',
           ),
       _direktoriCache = direktoriCache ?? getTemporaryDirectory,
       _pembuatHttpClient = pembuatHttpClient ?? HttpClient.new;

  final PlatformPembaruan _platform;
  final Uri _uriRilisTerbaru;
  final Future<Directory> Function() _direktoriCache;
  final HttpClient Function() _pembuatHttpClient;

  Future<InfoAplikasi?> ambilInfoAplikasi() {
    return _platform.ambilInfoAplikasi();
  }

  Future<bool> cekIzinPasangApk() {
    return _platform.cekIzinPasangApk();
  }

  Future<bool> bukaIzinPasangApk() {
    return _platform.bukaIzinPasangApk();
  }

  Future<HasilPasangApk> pasangApk(String path) {
    return _platform.pasangApk(path);
  }

  Future<void> hapusCachePembaruan() async {
    await _platform.hapusCachePembaruan();
    try {
      final cache = await _direktoriCache();
      final dir = Directory(p.join(cache.path, 'pembaruan'));
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    } catch (_) {
      return;
    }
  }

  Future<InfoRilis?> periksaRilisTerbaru({
    required InfoAplikasi infoAplikasi,
  }) async {
    final klien = _pembuatHttpClient();
    klien.connectionTimeout = const Duration(seconds: 10);
    try {
      final permintaan = await klien
          .getUrl(_uriRilisTerbaru)
          .timeout(const Duration(seconds: 10));
      permintaan.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      permintaan.headers.set(HttpHeaders.userAgentHeader, 'FoodCal-AI-Updater');
      permintaan.headers.set('X-GitHub-Api-Version', '2022-11-28');

      final respons = await permintaan.close().timeout(
        const Duration(seconds: 10),
      );
      if (respons.statusCode == HttpStatus.notFound) {
        await respons.drain<void>();
        return null;
      }
      if (respons.statusCode != HttpStatus.ok) {
        await respons.drain<void>();
        throw HttpException(
          'Gagal memeriksa pembaruan (HTTP ${respons.statusCode})',
          uri: _uriRilisTerbaru,
        );
      }

      final isi = await utf8.decoder
          .bind(respons)
          .join()
          .timeout(const Duration(seconds: 10));
      final terurai = jsonDecode(isi);
      if (terurai is! Map<String, dynamic>) {
        return null;
      }

      final rilis = uraiRilisGitHub(terurai, infoAplikasi.supportedAbis);
      if (rilis == null) return null;

      final versiLokal = VersiSemver.cobaUrai(infoAplikasi.versionName);
      if (versiLokal == null) return rilis;

      return rilis.versi.lebihBaruDari(versiLokal) ? rilis : null;
    } finally {
      klien.close(force: true);
    }
  }

  Future<String> unduhApk(
    InfoRilis rilis, {
    required void Function(int diterima, int total) onProgres,
    required bool Function() dibatalkan,
  }) async {
    final cacheDir = await _direktoriCache();
    final folderPembaruan = Directory(p.join(cacheDir.path, 'pembaruan'));
    await folderPembaruan.create(recursive: true);

    final namaAman = p
        .basename(rilis.asetApk.nama)
        .replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final jalurFinal = p.join(folderPembaruan.path, namaAman);
    final berkasFinal = File(jalurFinal);
    final ukuranHarapan = rilis.asetApk.ukuranBytes;

    if (ukuranHarapan > 0 &&
        await berkasFinal.exists() &&
        await berkasFinal.length() == ukuranHarapan) {
      onProgres(ukuranHarapan, ukuranHarapan);
      return berkasFinal.path;
    }

    final berkasSementara = File('$jalurFinal.part');
    if (await berkasSementara.exists()) {
      await berkasSementara.delete();
    }

    final uriUnduh = Uri.parse(rilis.asetApk.urlUnduh);
    final klien = _pembuatHttpClient();
    klien.connectionTimeout = const Duration(seconds: 15);
    IOSink? penampung;

    try {
      final permintaan = await klien
          .getUrl(uriUnduh)
          .timeout(const Duration(seconds: 15));
      permintaan.headers.set(HttpHeaders.userAgentHeader, 'FoodCal-AI-Updater');
      permintaan.followRedirects = true;
      permintaan.maxRedirects = 8;

      final respons = await permintaan.close().timeout(
        const Duration(seconds: 20),
      );
      if (respons.statusCode != HttpStatus.ok) {
        await respons.drain<void>();
        throw HttpException(
          'Gagal mengunduh pembaruan (HTTP ${respons.statusCode})',
          uri: uriUnduh,
        );
      }

      final total = respons.contentLength > 0
          ? respons.contentLength
          : ukuranHarapan;
      var diterima = 0;
      onProgres(0, total);

      penampung = berkasSementara.openWrite();
      await for (final potongan in respons) {
        if (dibatalkan()) {
          throw const UnduhanDibatalkanException();
        }
        penampung.add(potongan);
        diterima += potongan.length;
        onProgres(diterima, total);
        if (dibatalkan()) {
          throw const UnduhanDibatalkanException();
        }
      }

      await penampung.flush();
      await penampung.close();
      penampung = null;

      final ukuranAkhir = await berkasSementara.length();
      if (ukuranAkhir <= 0 ||
          (ukuranHarapan > 0 && ukuranAkhir != ukuranHarapan)) {
        throw const FileSystemException(
          'Ukuran berkas pembaruan tidak sesuai.',
        );
      }

      if (await berkasFinal.exists()) {
        await berkasFinal.delete();
      }
      await berkasSementara.rename(jalurFinal);
      return berkasFinal.path;
    } catch (_) {
      if (penampung != null) {
        try {
          await penampung.close();
        } catch (_) {}
      }
      if (await berkasSementara.exists()) {
        try {
          await berkasSementara.delete();
        } catch (_) {}
      }
      rethrow;
    } finally {
      klien.close(force: true);
    }
  }
}
