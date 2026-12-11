package arachat.messenger

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class AppConfigModuleTest {
  @Test
  fun `uses legacy install source lookup on Android 8`() {
    var legacyLookups = 0
    var api30Lookups = 0
    var api33Lookups = 0

    val source = AppConfigModule.installSourceForSdk(
      sdkInt = 26,
      legacyInstallSource = {
        legacyLookups += 1
        mapOf("installerPackageName" to "ru.vk.store")
      },
      api30InstallSource = {
        api30Lookups += 1
        emptyMap()
      },
      api33InstallSource = {
        api33Lookups += 1
        emptyMap()
      },
    )

    assertEquals(mapOf("installerPackageName" to "ru.vk.store"), source)
    assertEquals(1, legacyLookups)
    assertEquals(0, api30Lookups)
    assertEquals(0, api33Lookups)
  }

  @Test
  fun `uses install source info on Android 11`() {
    var legacyLookups = 0
    var api30Lookups = 0
    var api33Lookups = 0

    val source = AppConfigModule.installSourceForSdk(
      sdkInt = 30,
      legacyInstallSource = {
        legacyLookups += 1
        emptyMap()
      },
      api30InstallSource = {
        api30Lookups += 1
        mapOf("installerPackageName" to "ru.vk.store")
      },
      api33InstallSource = {
        api33Lookups += 1
        emptyMap()
      },
    )

    assertEquals(mapOf("installerPackageName" to "ru.vk.store"), source)
    assertEquals(0, legacyLookups)
    assertEquals(1, api30Lookups)
    assertEquals(0, api33Lookups)
  }

  @Test
  fun `uses package source metadata on Android 13`() {
    var legacyLookups = 0
    var api30Lookups = 0
    var api33Lookups = 0

    val source = AppConfigModule.installSourceForSdk(
      sdkInt = 33,
      legacyInstallSource = {
        legacyLookups += 1
        emptyMap()
      },
      api30InstallSource = {
        api30Lookups += 1
        emptyMap()
      },
      api33InstallSource = {
        api33Lookups += 1
        mapOf("isFileInstall" to true)
      },
    )

    assertEquals(mapOf("isFileInstall" to true), source)
    assertEquals(0, legacyLookups)
    assertEquals(0, api30Lookups)
    assertEquals(1, api33Lookups)
  }

  @Test
  fun `treats unavailable install source lookup as no source`() {
    val source = AppConfigModule.installSourceForSdk(
      sdkInt = 26,
      legacyInstallSource = { throw NoSuchMethodError("unavailable") },
      api30InstallSource = { emptyMap() },
      api33InstallSource = { emptyMap() },
    )

    assertTrue(source.isEmpty())
  }
}
