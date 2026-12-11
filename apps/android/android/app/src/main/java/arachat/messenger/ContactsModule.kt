package arachat.messenger

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.ContactsContract
import com.facebook.react.bridge.Arguments
import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReactContextBaseJavaModule
import com.facebook.react.bridge.ReactMethod
import com.facebook.react.module.annotations.ReactModule

@ReactModule(name = ContactsModule.NAME)
class ContactsModule(reactContext: ReactApplicationContext) : ReactContextBaseJavaModule(reactContext) {
  override fun getName(): String = NAME

  @ReactMethod
  fun listContacts(promise: Promise) {
    try {
      val contacts = linkedMapOf<String, DeviceContact>()
      val projection = arrayOf(
        ContactsContract.CommonDataKinds.Phone.CONTACT_ID,
        ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
        ContactsContract.CommonDataKinds.Phone.NUMBER,
      )
      val cursor = reactApplicationContext.contentResolver.query(
        ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
        projection,
        null,
        null,
        "${ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME} COLLATE NOCASE ASC",
      )

      cursor?.use {
        val idIndex = it.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.CONTACT_ID)
        val nameIndex = it.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME)
        val numberIndex = it.getColumnIndexOrThrow(ContactsContract.CommonDataKinds.Phone.NUMBER)

        while (it.moveToNext()) {
          val contactId = it.getString(idIndex)?.trim().orEmpty()
          val phoneNumber = it.getString(numberIndex)?.trim().orEmpty()
          if (contactId.isEmpty() || phoneNumber.isEmpty()) {
            continue
          }
          val displayName = it.getString(nameIndex)?.trim().takeUnless { name -> name.isNullOrEmpty() }
            ?: DEFAULT_CONTACT_NAME
          val contact = contacts.getOrPut(contactId) { DeviceContact(contactId, displayName) }
          contact.phoneNumbers.add(phoneNumber)
        }
      }

      val result = Arguments.createArray()
      contacts.values.forEach { contact ->
        if (contact.phoneNumbers.isEmpty()) {
          return@forEach
        }
        val item = Arguments.createMap()
        item.putString("id", contact.id)
        item.putString("name", contact.name)
        val phoneNumbers = Arguments.createArray()
        contact.phoneNumbers.forEach(phoneNumbers::pushString)
        item.putArray("phoneNumbers", phoneNumbers)
        result.pushMap(item)
      }
      promise.resolve(result)
    } catch (error: SecurityException) {
      promise.reject("CONTACTS_PERMISSION_DENIED", "Contacts permission is required.", error)
    } catch (error: Exception) {
      promise.reject("CONTACTS_UNAVAILABLE", "Could not read device contacts.", error)
    }
  }

  @ReactMethod
  fun openInvite(phoneNumber: String, message: String, promise: Promise) {
    val recipient = phoneNumber.trim()
    if (recipient.isEmpty()) {
      promise.reject("CONTACT_PHONE_INVALID", "Contact phone number is required.")
      return
    }

    try {
      val intent = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:${Uri.encode(recipient)}"))
        .putExtra("sms_body", message.trim())
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
      reactApplicationContext.startActivity(intent)
      promise.resolve(null)
    } catch (error: ActivityNotFoundException) {
      promise.reject("SMS_UNAVAILABLE", "No SMS application is available.", error)
    } catch (error: Exception) {
      promise.reject("SMS_UNAVAILABLE", "Could not open the SMS application.", error)
    }
  }

  private data class DeviceContact(
    val id: String,
    val name: String,
    val phoneNumbers: LinkedHashSet<String> = linkedSetOf(),
  )

  companion object {
    const val NAME = "AraChatContacts"
    private const val DEFAULT_CONTACT_NAME = "Contact"
  }
}
