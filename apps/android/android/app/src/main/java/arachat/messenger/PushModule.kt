package arachat.messenger

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.module.annotations.ReactModule
import com.facebook.react.modules.core.PermissionAwareActivity
import com.facebook.react.modules.core.PermissionListener
import ru.rustore.sdk.universalpush.RuStoreUniversalPushClient
import java.lang.ref.WeakReference

@ReactModule(name = PushModule.NAME)
class PushModule(reactContext: ReactApplicationContext) : ReactContextBaseJavaModule(reactContext) {
  init {
    synchronized(notificationOpenLock) {
      activeModule = WeakReference(this)
    }
    if (pushInitialized()) {
      RuStoreUniversalPushClient.setOnNewTokenListener { provider, token ->
        emitToken(provider, token)
      }
    }
  }

  override fun getName(): String = NAME

  @ReactMethod
  fun getTokens(promise: Promise) {
    val selectedProvider = PushProviderSelector.select(reactApplicationContext)
    if (!pushInitialized()) {
      promise.resolve(Arguments.createMap())
      return
    }
    RuStoreUniversalPushClient.getTokens()
      .addOnSuccessListener { tokens ->
        val result = Arguments.createMap()
        val token = tokens[selectedProvider.sdkKey]
        if (!token.isNullOrBlank()) {
          result.putString(selectedProvider.sdkKey, token)
        }
        promise.resolve(result)
      }
      .addOnFailureListener {
        promise.reject("PUSH_TOKENS_UNAVAILABLE", "Не удалось получить push-токены.")
      }
  }

  @ReactMethod
  fun getNotificationPermissionStatus(promise: Promise) {
    if (!pushInitialized()) {
      promise.resolve(PERMISSION_DENIED)
      return
    }
    promise.resolve(notificationPermissionStatus())
  }

  @ReactMethod
  fun requestNotificationPermission(promise: Promise) {
    if (!pushInitialized()) {
      promise.resolve(PERMISSION_DENIED)
      return
    }
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
      promise.resolve(PERMISSION_GRANTED)
      return
    }

    if (reactApplicationContext.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) {
      promise.resolve(PERMISSION_GRANTED)
      return
    }

    val activity = reactApplicationContext.currentActivity as? PermissionAwareActivity
    if (activity == null) {
      promise.reject("ACTIVITY_UNAVAILABLE", "Невозможно запросить разрешение без активного экрана.")
      return
    }

    reactApplicationContext.getSharedPreferences("push_permission", 0)
      .edit().putBoolean("firebase_restore_prompted", true).apply()
    activity.requestPermissions(
      arrayOf(Manifest.permission.POST_NOTIFICATIONS),
      NOTIFICATION_PERMISSION_REQUEST_CODE,
      PermissionListener { requestCode, _, grantResults ->
        if (requestCode == NOTIFICATION_PERMISSION_REQUEST_CODE) {
          promise.resolve(
            if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
              PERMISSION_GRANTED
            } else {
              PERMISSION_DENIED
            },
          )
          true
        } else {
          false
        }
      },
    )
  }

  @ReactMethod
  fun shouldRequestRestoredPushPermission(promise: Promise) {
    val prompted = reactApplicationContext.getSharedPreferences("push_permission", 0)
      .getBoolean("firebase_restore_prompted", false)
    promise.resolve(
      pushInitialized() && PushProviderSelector.select(reactApplicationContext) == AndroidPushProvider.FCM && !prompted,
    )
  }

  private fun pushInitialized(): Boolean =
    (reactApplicationContext.applicationContext as? MainApplication)?.pushInitialized == true

  @ReactMethod
  fun getPendingNotificationOpen(promise: Promise) {
    val notificationOpen = synchronized(notificationOpenLock) {
      val pending = pendingNotificationOpen
      pendingNotificationOpen = null
      pending
    }
    promise.resolve(notificationOpen?.toWritableMap())
  }

  @ReactMethod
  fun setNotificationOpenListenerActive(active: Boolean) {
    synchronized(notificationOpenLock) {
      notificationOpenListenerActive = active
    }
    if (active) {
      emitPendingNotificationOpen()
    }
  }

  @ReactMethod
  fun clearMessageNotificationsForChat(chatId: String) {
    PushNotificationHandler.clearMessageNotificationsForChat(reactApplicationContext, chatId)
  }

  @ReactMethod
  fun addListener(eventName: String) = Unit

  @ReactMethod
  fun removeListeners(count: Double) = Unit

  private fun notificationPermissionStatus(): String =
    if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
      reactApplicationContext.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
    ) {
      PERMISSION_GRANTED
    } else {
      PERMISSION_DENIED
  }

  private fun emitToken(provider: String, token: String) {
    if (provider != PushProviderSelector.select(reactApplicationContext).sdkKey || token.isBlank()) {
      return
    }

    val payload = Arguments.createMap().apply {
      putString("provider", provider)
      putString("token", token)
    }
    if (!reactApplicationContext.hasActiveReactInstance()) {
      return
    }
    reactApplicationContext
      .getJSModule(com.facebook.react.modules.core.DeviceEventManagerModule.RCTDeviceEventEmitter::class.java)
      .emit(TOKEN_EVENT, payload)
  }

  private fun emitPendingNotificationOpen() {
    val notificationOpen = synchronized(notificationOpenLock) {
      if (!notificationOpenListenerActive || !reactApplicationContext.hasActiveReactInstance()) {
        null
      } else {
        val pending = pendingNotificationOpen
        pendingNotificationOpen = null
        pending
      }
    } ?: return

    reactApplicationContext
      .getJSModule(com.facebook.react.modules.core.DeviceEventManagerModule.RCTDeviceEventEmitter::class.java)
      .emit(NOTIFICATION_OPEN_EVENT, notificationOpen.toWritableMap())
  }

  private fun PushNotificationHandler.NotificationOpen.toWritableMap() = Arguments.createMap().apply {
    putString("kind", "message")
    chatId?.let { putString("chat_id", it) }
    messageId?.let { putString("message_id", it) }
    notificationId?.let { putString("notification_id", it) }
  }

  companion object {
    const val NAME = "AraChatPush"
    const val TOKEN_EVENT = "AraChatPushToken"
    const val NOTIFICATION_OPEN_EVENT = "AraChatNotificationOpen"
    private const val NOTIFICATION_PERMISSION_REQUEST_CODE = 7431
    private const val PERMISSION_GRANTED = "granted"
    private const val PERMISSION_DENIED = "denied"
    private val notificationOpenLock = Any()
    private var activeModule: WeakReference<PushModule>? = null
    private var pendingNotificationOpen: PushNotificationHandler.NotificationOpen? = null
    private var notificationOpenListenerActive = false

    fun handleNotificationIntent(intent: android.content.Intent?) {
      val notificationOpen = intent?.let(PushNotificationHandler::notificationOpenFromIntent) ?: return
      val module = synchronized(notificationOpenLock) {
        pendingNotificationOpen = notificationOpen
        activeModule?.get()
      }
      module?.emitPendingNotificationOpen()
    }
  }
}
