package arachat.messenger

import com.facebook.react.BaseReactPackage
import com.facebook.react.bridge.NativeModule
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.module.model.ReactModuleInfo
import com.facebook.react.module.model.ReactModuleInfoProvider
import com.facebook.react.uimanager.ViewManager
import com.oney.WebRTCModule.RTCVideoViewManager
import com.oney.WebRTCModule.WebRTCModule

/**
 * Defers WebRTC initialization until JavaScript first accesses WebRTCModule.
 *
 * The upstream package creates WebRTCModule eagerly, which blocks React instance startup on Android 8.
 * RTCVideoViewManager remains registered so RTCView continues to work for video calls and PiP.
 */
class WebRtcPackage : BaseReactPackage() {
  override fun getModule(name: String, reactContext: ReactApplicationContext): NativeModule? =
    if (name == WEB_RTC_MODULE_NAME) WebRTCModule(reactContext) else null

  override fun createViewManagers(
    reactContext: ReactApplicationContext,
  ): List<ViewManager<in Nothing, in Nothing>> = createViewManagers()

  override fun getReactModuleInfoProvider(): ReactModuleInfoProvider =
    ReactModuleInfoProvider {
      mapOf(
        WEB_RTC_MODULE_NAME to
          ReactModuleInfo(
            name = WEB_RTC_MODULE_NAME,
            className = WebRTCModule::class.java.name,
            canOverrideExistingModule = false,
            needsEagerInit = false,
            isCxxModule = false,
            isTurboModule = false,
          ),
      )
    }

  companion object {
    const val WEB_RTC_MODULE_NAME = "WebRTCModule"

    @Suppress("UNCHECKED_CAST")
    internal fun createViewManagers(): List<ViewManager<in Nothing, in Nothing>> =
      listOf(RTCVideoViewManager()) as List<ViewManager<in Nothing, in Nothing>>
  }
}
