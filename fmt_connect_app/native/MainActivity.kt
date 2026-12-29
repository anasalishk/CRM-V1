package com.findmytutor.fmt_connect

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.ContactsContract.CommonDataKinds.Phone
import android.provider.Settings
import android.telephony.PhoneNumberUtils
import android.telephony.TelephonyManager
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale
import java.util.concurrent.Executors

/**
 * Small bridge for the two things Flutter can't do by itself here:
 *  - read the phone's own contact names (READ_CONTACTS, read-only)
 *  - open a downloaded chat file in whichever app the phone has for it
 *
 * Copied over the generated MainActivity by tool/patch_android.py.
 * The Dart side is lib/services/device.dart.
 */
class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())
    private var pendingPermission: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "contactsStatus" ->
                        result.success(if (canReadContacts()) "granted" else "denied")
                    "requestContacts" -> requestContacts(result)
                    "loadContacts" -> loadContacts(result)
                    "openFile" -> openFile(
                        call.argument<String>("path") ?: "",
                        call.argument<String>("mime") ?: "*/*",
                        result,
                    )
                    "openAppSettings" -> {
                        startActivity(
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null),
                            ),
                        )
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun canReadContacts(): Boolean =
        checkSelfPermission(Manifest.permission.READ_CONTACTS) ==
            PackageManager.PERMISSION_GRANTED

    private fun requestContacts(result: MethodChannel.Result) {
        if (canReadContacts()) {
            result.success("granted")
            return
        }
        // A second request while the dialog is up would strand the first one.
        pendingPermission?.success("denied")
        pendingPermission = result
        requestPermissions(arrayOf(Manifest.permission.READ_CONTACTS), REQUEST_CONTACTS)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<String>,
        grantResults: IntArray,
    ) {
        if (requestCode != REQUEST_CONTACTS) {
            super.onRequestPermissionsResult(requestCode, permissions, grantResults)
            return
        }
        val answer = when {
            canReadContacts() -> "granted"
            shouldShowRequestPermissionRationale(Manifest.permission.READ_CONTACTS) -> "denied"
            // Android no longer shows the dialog; only the settings page can change it.
            else -> "blocked"
        }
        pendingPermission?.success(answer)
        pendingPermission = null
    }

    /** Flat list of name, number, E.164 number ("" when unknown), repeated. */
    private fun loadContacts(result: MethodChannel.Result) {
        if (!canReadContacts()) {
            result.success(emptyList<String>())
            return
        }
        val country = phoneCountry()
        worker.execute {
            val out = ArrayList<String>()
            try {
                contentResolver.query(
                    Phone.CONTENT_URI,
                    arrayOf(Phone.DISPLAY_NAME, Phone.NUMBER, Phone.NORMALIZED_NUMBER),
                    null,
                    null,
                    null,
                )?.use { c ->
                    while (c.moveToNext()) {
                        val name = c.getString(0) ?: continue
                        val number = c.getString(1) ?: continue
                        val e164 = c.getString(2)
                            ?: PhoneNumberUtils.formatNumberToE164(number, country)
                            ?: ""
                        out.add(name)
                        out.add(number)
                        out.add(e164)
                    }
                }
                main.post { result.success(out) }
            } catch (e: Exception) {
                main.post { result.error("contacts", e.message, null) }
            }
        }
    }

    private fun phoneCountry(): String {
        val tm = getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager
        val iso = tm?.simCountryIso?.takeIf { it.isNotEmpty() }
            ?: tm?.networkCountryIso?.takeIf { it.isNotEmpty() }
            ?: Locale.getDefault().country
        return iso.uppercase(Locale.ROOT)
    }

    private fun openFile(path: String, mime: String, result: MethodChannel.Result) {
        try {
            val uri = FileProvider.getUriForFile(this, "$packageName.files", File(path))
            startActivity(
                Intent(Intent.ACTION_VIEW)
                    .setDataAndType(uri, mime)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
            )
            result.success(true)
        } catch (e: ActivityNotFoundException) {
            result.success(false)
        } catch (e: IllegalArgumentException) {
            result.success(false)
        }
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }

    private companion object {
        const val CHANNEL = "fmt_connect/device"
        const val REQUEST_CONTACTS = 4107
    }
}
