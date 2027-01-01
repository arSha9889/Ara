package arachat.messenger

import android.app.Application
import com.facebook.react.PackageList
import com.facebook.react.ReactApplication
import com.facebook.react.ReactHost
import com.facebook.react.ReactNativeApplicationEntryPoint.loadReactNative
import com.facebook.react.defaults.DefaultReactHost.getDefaultReactHost
import com.google.firebase.FirebaseApp
import ru.rustore.sdk.pushclient.common.logger.Logger
import ru.rustore.sdk.universalpush.RuStoreUniversalPushClient
import ru.rustore.sdk.universalpush.firebase.provides.FirebasePushProvider
import ru.rustore.sdk.universalpush.rustore.providers.RuStorePushProvider

class MainApplication : Application(), ReactApplication {
  var pushInitialized: Boolean = false
    private set

  override val reactHost: ReactHost by lazy {
    getDefaultReactHost(
      context = applicationContext,
      packageList =
        PackageList(this).packages.apply {
          add(AppConfigPackage())
          add(WebRtcPackage())
        },
    )
  }

  override fun onCreate() {
    super.onCreate()
    pushInitialized = initializePushProviders()
    if (pushInitialized) {
      PushNotificationHandler.install(this)
    }
    loadReactNative(this)
  }

  private fun initializePushProviders(): Boolean {
    val selectedProvider = PushProviderSelector.select(this)
    val rustoreProvider = if (selectedProvider == AndroidPushProvider.RUSTORE) BuildConfig.RUSTORE_PUSH_PROJECT_ID.trim().takeIf { it.isNotEmpty() }?.let { projectId ->
      RuStorePushProvider(
        application = this,
        projectId = projectId,
        logger = PushLogger,
      )
    } else null
    val firebaseProvider = if (selectedProvider == AndroidPushProvider.FCM && FirebaseApp.getApps(this).isNotEmpty()) {
      FirebasePushProvider(context = this)
    } else null
    if (rustoreProvider == null && firebaseProvider == null) return false

    RuStoreUniversalPushClient.init(
      context = this,
      rustore = rustoreProvider,
      firebase = firebaseProvider,
    )
    return true
  }

  private object PushLogger : Logger {
    override fun verbose(message: String, throwable: Throwable?) = Unit

    override fun debug(message: String, throwable: Throwable?) = Unit

    override fun info(message: String, throwable: Throwable?) = Unit

    override fun warn(message: String, throwable: Throwable?) = Unit

    override fun error(message: String, throwable: Throwable?) = Unit

    override fun createLogger(tag: String): Logger = this

    override fun createLogger(any: Any): Logger = this
  }
}
