package arachat.messenger

import com.oney.WebRTCModule.RTCVideoViewManager
import com.oney.WebRTCModule.WebRTCModule
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class WebRtcPackageTest {
  @Test
  fun `registers WebRTCModule for lazy non-Turbo initialization`() {
    val module = WebRtcPackage()
      .getReactModuleInfoProvider()
      .getReactModuleInfos()[WebRtcPackage.WEB_RTC_MODULE_NAME]

    requireNotNull(module)
    assertEquals(WebRTCModule::class.java.name, module.className)
    assertFalse(module.needsEagerInit)
    assertFalse(module.isTurboModule)
  }

  @Test
  fun `keeps RTCVideoViewManager registered`() {
    val managers = WebRtcPackage.createViewManagers()

    assertEquals(1, managers.size)
    assertTrue(managers.single() is RTCVideoViewManager)
  }
}
