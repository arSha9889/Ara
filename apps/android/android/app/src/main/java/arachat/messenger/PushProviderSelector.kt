package arachat.messenger

import android.content.Context
import android.os.Build

enum class AndroidPushProvider(val sdkKey: String) {
  RUSTORE("rustore"),
  FCM("firebase"),
}

object PushProviderSelector {
  private const val RUSTORE_INSTALLER_PACKAGE = "ru.vk.store"

  fun select(context: Context): AndroidPushProvider = select(installerPackageName(context))

  fun select(installerPackageName: String?): AndroidPushProvider =
    if (installerPackageName == RUSTORE_INSTALLER_PACKAGE) {
      AndroidPushProvider.RUSTORE
    } else {
      AndroidPushProvider.FCM
    }

  private fun installerPackageName(context: Context): String? =
    installerPackageNameForSdk(
      sdkInt = Build.VERSION.SDK_INT,
      legacyInstallerPackageName = {
        @Suppress("DEPRECATION")
        context.packageManager.getInstallerPackageName(context.packageName)
      },
      api30InstallerPackageName = {
        Api30InstallerPackageName.get(context)
      },
    )

  internal fun installerPackageNameForSdk(
    sdkInt: Int,
    legacyInstallerPackageName: () -> String?,
    api30InstallerPackageName: () -> String?,
  ): String? =
    try {
      if (sdkInt >= Build.VERSION_CODES.R) {
        api30InstallerPackageName()
      } else {
        legacyInstallerPackageName()
      }
    } catch (_: NoSuchMethodError) {
      null
    } catch (_: Exception) {
      null
    }
}

private object Api30InstallerPackageName {
  fun get(context: Context): String? =
    context.packageManager
      .getInstallSourceInfo(context.packageName)
      .installingPackageName
}
