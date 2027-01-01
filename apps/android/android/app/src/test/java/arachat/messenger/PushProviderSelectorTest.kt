package arachat.messenger

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class PushProviderSelectorTest {
  @Test
  fun `selects RuStore only for its exact installer package`() {
    assertEquals(
      AndroidPushProvider.RUSTORE,
      PushProviderSelector.select("ru.vk.store"),
    )
    assertEquals(AndroidPushProvider.FCM, PushProviderSelector.select("ru.vk.store.beta"))
  }

  @Test
  fun `selects Firebase for Google Play direct and unknown installations`() {
    assertEquals(AndroidPushProvider.FCM, PushProviderSelector.select("com.android.vending"))
    assertEquals(AndroidPushProvider.FCM, PushProviderSelector.select("com.android.packageinstaller"))
    assertEquals(AndroidPushProvider.FCM, PushProviderSelector.select(null))
  }

  @Test
  fun `uses the legacy installer lookup on Android 8`() {
    var legacyLookups = 0
    var api30Lookups = 0

    val installerPackageName = PushProviderSelector.installerPackageNameForSdk(
      sdkInt = 26,
      legacyInstallerPackageName = {
        legacyLookups += 1
        "ru.vk.store"
      },
      api30InstallerPackageName = {
        api30Lookups += 1
        "unexpected"
      },
    )

    assertEquals("ru.vk.store", installerPackageName)
    assertEquals(1, legacyLookups)
    assertEquals(0, api30Lookups)
  }

  @Test
  fun `uses install source info only on Android 11 and newer`() {
    var legacyLookups = 0
    var api30Lookups = 0

    val installerPackageName = PushProviderSelector.installerPackageNameForSdk(
      sdkInt = 30,
      legacyInstallerPackageName = {
        legacyLookups += 1
        "unexpected"
      },
      api30InstallerPackageName = {
        api30Lookups += 1
        "ru.vk.store"
      },
    )

    assertEquals("ru.vk.store", installerPackageName)
    assertEquals(0, legacyLookups)
    assertEquals(1, api30Lookups)
  }

  @Test
  fun `treats unavailable installer lookup as no installer`() {
    assertNull(
      PushProviderSelector.installerPackageNameForSdk(
        sdkInt = 26,
        legacyInstallerPackageName = { throw NoSuchMethodError("unavailable") },
        api30InstallerPackageName = { "unexpected" },
      ),
    )
  }
}
