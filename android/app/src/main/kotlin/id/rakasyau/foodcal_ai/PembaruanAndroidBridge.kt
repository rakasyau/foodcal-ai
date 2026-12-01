package id.rakasyau.foodcal_ai

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

object PembaruanAndroidBridge {
    private const val KANAL_PEMBARUAN = "id.rakasyau.foodcal_ai/pembaruan"

    fun daftarkan(context: Context, flutterEngine: FlutterEngine) {
        val kanal = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            KANAL_PEMBARUAN,
        )
        val appContext = context.applicationContext
        kanal.setMethodCallHandler { panggilan, hasil ->
            when (panggilan.method) {
                "infoAplikasi" -> {
                    try {
                        val pm = appContext.packageManager
                        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            pm.getPackageInfo(
                                appContext.packageName,
                                PackageManager.PackageInfoFlags.of(0),
                            )
                        } else {
                            @Suppress("DEPRECATION")
                            pm.getPackageInfo(appContext.packageName, 0)
                        }
                        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            info.longVersionCode
                        } else {
                            @Suppress("DEPRECATION")
                            info.versionCode.toLong()
                        }
                        hasil.success(
                            mapOf(
                                "versionName" to (info.versionName ?: "1.8.0"),
                                "versionCode" to versionCode,
                                "supportedAbis" to Build.SUPPORTED_ABIS.toList(),
                                "packageName" to appContext.packageName,
                            ),
                        )
                    } catch (e: Throwable) {
                        hasil.error("INFO_GAGAL", e.message, null)
                    }
                }

                "izinPasangApk" -> {
                    val diizinkan = appContext.packageManager.canRequestPackageInstalls()
                    hasil.success(diizinkan)
                }

                "bukaIzinPasangApk" -> {
                    val terbuka = try {
                        val intent = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:${appContext.packageName}"),
                        ).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        appContext.startActivity(intent)
                        true
                    } catch (_: Throwable) {
                        false
                    }
                    hasil.success(terbuka)
                }

                "pasangApk" -> {
                    val jalur = panggilan.argument<String>("path")
                    if (jalur.isNullOrBlank()) {
                        hasil.success("gagal")
                        return@setMethodCallHandler
                    }
                    val berkas = File(jalur)
                    if (!berkas.exists() || berkas.length() <= 0L) {
                        hasil.success("gagal")
                        return@setMethodCallHandler
                    }
                    if (!appContext.packageManager.canRequestPackageInstalls()) {
                        hasil.success("perlu_izin")
                        return@setMethodCallHandler
                    }
                    val status = try {
                        val uri = FileProvider.getUriForFile(
                            appContext,
                            "${appContext.packageName}.pembaruan.fileprovider",
                            berkas,
                        )
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(
                                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                    Intent.FLAG_ACTIVITY_NEW_TASK,
                            )
                        }
                        appContext.startActivity(intent)
                        "diluncurkan"
                    } catch (_: Throwable) {
                        "gagal"
                    }
                    hasil.success(status)
                }

                "hapusCachePembaruan" -> {
                    try {
                        val dir = File(appContext.cacheDir, "pembaruan")
                        if (dir.exists()) {
                            dir.deleteRecursively()
                        }
                        hasil.success(true)
                    } catch (_: Throwable) {
                        hasil.success(false)
                    }
                }

                else -> hasil.notImplemented()
            }
        }
    }
}
