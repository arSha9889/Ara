package arachat.messenger

import android.content.pm.PackageInstaller
import android.os.Build
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.module.annotations.ReactModule
import java.util.UUID

@ReactModule(name = AppConfigModule.NAME)
class AppConfigModule(reactContext: ReactApplicationContext) : ReactContextBaseJavaModule(reactContext) {
  override fun getName(): String = NAME

  override fun getConstants(): Map<String, Any> = mapOf(
    "apiBaseUrl" to BuildConfig.API_BASE_URL,
    "appVersion" to BuildConfig.VERSION_NAME,
    "appVersionCode" to BuildConfig.VERSION_CODE,
    "releaseChannel" to BuildConfig.DISTRIBUTION_CHANNEL,
    "deviceLanguage" to reactApplicationContext.resources.configuration.locales[0].toLanguageTag(),
    "installSource" to installSource(),
  )

  @ReactMethod
  fun createDeviceId(promise: Promise) {
    promise.resolve("android-${UUID.randomUUID()}")
  }

  private fun installSource(): Map<String, Any> =
    installSourceForSdk(
      sdkInt = Build.VERSION.SDK_INT,
      legacyInstallSource = {
        legacyInstallSource(reactApplicationContext)
      },
      api30InstallSource = {
        Api30InstallSource.get(reactApplicationContext)
      },
      api33InstallSource = {
        Api33InstallSource.get(reactApplicationContext)
      },
    )

  companion object {
    const val NAME = "AppConfig"

    internal fun installSourceForSdk(
      sdkInt: Int,
      legacyInstallSource: () -> Map<String, Any>,
      api30InstallSource: () -> Map<String, Any>,
      api33InstallSource: () -> Map<String, Any>,
    ): Map<String, Any> =
      try {
        when {
          sdkInt >= Build.VERSION_CODES.TIRAMISU -> api33InstallSource()
          sdkInt >= Build.VERSION_CODES.R -> api30InstallSource()
          else -> legacyInstallSource()
        }
      } catch (_: LinkageError) {
        emptyMap()
      } catch (_: Exception) {
        emptyMap()
      }

    private fun legacyInstallSource(reactContext: ReactApplicationContext): Map<String, Any> {
      @Suppress("DEPRECATION")
      val installerPackageName = reactContext.packageManager.getInstallerPackageName(reactContext.packageName)

      return installerPackageName
        ?.takeIf { it.isNotBlank() }
        ?.let { mapOf("installerPackageName" to it) }
        ?: emptyMap()
    }
  }
}

private object Api30InstallSource {
  fun get(reactContext: ReactApplicationContext): Map<String, Any> =
    reactContext.packageManager
      .getInstallSourceInfo(reactContext.packageName)
      .installingPackageName
      ?.takeIf { it.isNotBlank() }
      ?.let { mapOf("installerPackageName" to it) }
      ?: emptyMap()
}

private object Api33InstallSource {
  fun get(reactContext: ReactApplicationContext): Map<String, Any> {
    val sourceInfo = reactContext.packageManager.getInstallSourceInfo(reactContext.packageName)

    return mutableMapOf<String, Any>(
      "packageSource" to sourceInfo.packageSource,
      "isFileInstall" to (
        sourceInfo.packageSource == PackageInstaller.PACKAGE_SOURCE_LOCAL_FILE ||
          sourceInfo.packageSource == PackageInstaller.PACKAGE_SOURCE_DOWNLOADED_FILE
        ),
    ).apply {
      sourceInfo.installingPackageName
        ?.takeIf { it.isNotBlank() }
        ?.let { put("installerPackageName", it) }
    }
  }
}
