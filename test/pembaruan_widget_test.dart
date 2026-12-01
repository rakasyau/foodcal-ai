import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodcal_ai/app/pembaruan_provider.dart';
import 'package:foodcal_ai/app/providers.dart';
import 'package:foodcal_ai/app/theme.dart';
import 'package:foodcal_ai/domain/model.dart';
import 'package:foodcal_ai/domain/pembaruan.dart';
import 'package:foodcal_ai/domain/rekap.dart';
import 'package:foodcal_ai/features/beranda/beranda_page.dart';
import 'package:foodcal_ai/features/pengaturan/pengaturan_page.dart';

class _PembaruanUjiNotifier extends PembaruanNotifier {
  _PembaruanUjiNotifier(this._awal);

  final StatusPembaruan _awal;

  @override
  StatusPembaruan build() => _awal;
}

StatusPembaruan _statusTersedia() {
  return StatusPembaruan(
    tahap: TahapPembaruan.tersedia,
    infoAplikasi: const InfoAplikasi(
      versionName: '1.8.0',
      versionCode: 19,
      supportedAbis: ['arm64-v8a'],
    ),
    rilisTersedia: InfoRilis(
      tag: 'v1.9.0',
      versi: VersiSemver.cobaUrai('1.9.0')!,
      namaRilis: 'FoodCal AI v1.9.0',
      catatan: 'Pembaruan model klasifikasi dan peningkatan kecepatan.',
      urlHalaman: 'https://github.com/rakasyau/foodcal-ai/releases/tag/v1.9.0',
      asetApk: const AsetRilis(
        nama: 'FoodCalAI-1.9.0-arm64-v8a.apk',
        urlUnduh: 'https://example.com/app.apk',
        ukuranBytes: 25165824,
      ),
    ),
  );
}

void main() {
  testWidgets(
    'Beranda menampilkan banner pembaruan, tombol Perbarui, dan sheet detail tanpa overflow pada 360dp',
    (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final status = _statusTersedia();

      for (final tema in <ThemeData>[AppTema.terang(), AppTema.gelap()]) {
        await tester.pumpWidget(
          ProviderScope(
            key: UniqueKey(),
            overrides: [
              pengaturanProvider.overrideWith((ref) async => Pengaturan.bawaan),
              rekapHariProvider.overrideWith((ref, _) async => RekapHarian.kosong),
              entriHariProvider.overrideWith((ref, _) async => const []),
              rekapRentangProvider.overrideWith((ref, _) async => const []),
              pembaruanProvider.overrideWith(
                () => _PembaruanUjiNotifier(status),
              ),
            ],
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 800),
                textScaler: TextScaler.linear(1.15),
              ),
              child: MaterialApp(
                theme: tema,
                home: const Scaffold(body: BerandaPage()),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Update v1.9.0'), findsOneWidget);
        expect(find.text('Pembaruan aplikasi tersedia'), findsOneWidget);
        expect(find.text('Perbarui'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await tester.tap(find.text('Perbarui'));
      await tester.pumpAndSettle();

      expect(find.text('Pembaruan tersedia'), findsOneWidget);
      expect(find.text('v1.8.0 → v1.9.0 · 24,0 MB'), findsOneWidget);
      expect(
        find.text('Pembaruan model klasifikasi dan peningkatan kecepatan.'),
        findsOneWidget,
      );
      expect(find.text('Perbarui Sekarang'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Pengaturan menampilkan baris pembaruan aplikasi dan versi', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          pengaturanProvider.overrideWith((ref) async => Pengaturan.bawaan),
          pembaruanProvider.overrideWith(
            () => _PembaruanUjiNotifier(_statusTersedia()),
          ),
        ],
        child: MaterialApp(
          theme: AppTema.terang(),
          home: const PengaturanPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('FoodCal AI v1.8.0 · inferensi berjalan luring'),
      250,
    );
    await tester.pumpAndSettle();

    expect(find.text('Pembaruan aplikasi'), findsOneWidget);
    expect(find.text('Tersedia v1.9.0 · ketuk untuk perbarui'), findsOneWidget);
    expect(find.text('Update'), findsOneWidget);
    expect(
      find.text('FoodCal AI v1.8.0 · inferensi berjalan luring'),
      findsOneWidget,
    );
  });
}
