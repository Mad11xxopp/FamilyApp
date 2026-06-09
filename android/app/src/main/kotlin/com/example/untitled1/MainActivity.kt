package com.example.untitled1

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.provider.OpenableColumns
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterFragmentActivity() {
    private val locationChannel = "family_hub/location"
    private val documentPickerChannel = "family_hub/document_picker"
    private val locationPermissionRequest = 7301
    private val documentPickerRequest = 7302
    private var pendingLocationResult: MethodChannel.Result? = null
    private var pendingDocumentResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            locationChannel
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getCurrentLocation" -> getCurrentLocation(result)
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            documentPickerChannel
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickPdf" -> pickPdf(result)
                else -> result.notImplemented()
            }
        }
    }

    private fun pickPdf(result: MethodChannel.Result) {
        if (pendingDocumentResult != null) {
            result.error("PICKER_BUSY", "A document picker is already open.", null)
            return
        }

        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/pdf"
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        }

        pendingDocumentResult = result
        try {
            startActivityForResult(intent, documentPickerRequest)
        } catch (error: Exception) {
            pendingDocumentResult = null
            result.error("NO_PICKER", error.message, null)
        }
    }

    private fun getCurrentLocation(result: MethodChannel.Result) {
        if (!hasLocationPermission()) {
            pendingLocationResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION
                ),
                locationPermissionRequest
            )
            return
        }
        resolveLocation(result)
    }

    private fun hasLocationPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.ACCESS_COARSE_LOCATION
            ) == PackageManager.PERMISSION_GRANTED
    }

    private fun resolveLocation(result: MethodChannel.Result) {
        val manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val providers = listOf(
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER
        ).filter { provider ->
            try {
                manager.isProviderEnabled(provider)
            } catch (_: Exception) {
                false
            }
        }

        if (providers.isEmpty()) {
            result.error("LOCATION_DISABLED", "Location is disabled on this device.", null)
            return
        }

        val lastLocation = providers
            .mapNotNull { provider ->
                try {
                    manager.getLastKnownLocation(provider)
                } catch (_: SecurityException) {
                    null
                }
            }
            .maxByOrNull { it.time }

        if (lastLocation != null) {
            result.success(locationToMap(lastLocation))
            return
        }

        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                try {
                    manager.removeUpdates(this)
                } catch (_: SecurityException) {
                }
                result.success(locationToMap(location))
            }

            override fun onProviderDisabled(provider: String) {}
            override fun onProviderEnabled(provider: String) {}
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
        }

        try {
            manager.requestSingleUpdate(providers.first(), listener, Looper.getMainLooper())
        } catch (error: SecurityException) {
            result.error("LOCATION_PERMISSION", error.message, null)
        } catch (error: Exception) {
            result.error("LOCATION_UNAVAILABLE", error.message, null)
        }
    }

    private fun locationToMap(location: Location): Map<String, Any> {
        return mapOf(
            "lat" to location.latitude,
            "lng" to location.longitude,
            "accuracy" to location.accuracy.toDouble(),
            "timestamp" to location.time
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != locationPermissionRequest) return

        val result = pendingLocationResult ?: return
        pendingLocationResult = null
        if (grantResults.any { it == PackageManager.PERMISSION_GRANTED }) {
            resolveLocation(result)
        } else {
            result.error("LOCATION_PERMISSION", "Location permission was denied.", null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != documentPickerRequest) return

        val result = pendingDocumentResult ?: return
        pendingDocumentResult = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(null)
            return
        }

        val uri = data.data ?: run {
            result.success(null)
            return
        }

        try {
            contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION
            )
        } catch (_: Exception) {
        }

        try {
            result.success(copyPdfToAppStorage(uri))
        } catch (error: Exception) {
            result.error("COPY_FAILED", error.message, null)
        }
    }

    private fun copyPdfToAppStorage(uri: Uri): Map<String, Any?> {
        val displayName = queryDisplayName(uri)
        val mimeType = contentResolver.getType(uri) ?: "application/pdf"
        val documentsDir = File(filesDir, "family_documents")
        if (!documentsDir.exists()) {
            documentsDir.mkdirs()
        }

        val safeName = sanitizeFileName(displayName)
        val targetName = if (safeName.lowercase().endsWith(".pdf")) {
            "${System.currentTimeMillis()}_$safeName"
        } else {
            "${System.currentTimeMillis()}_$safeName.pdf"
        }
        val target = File(documentsDir, targetName)
        val input = contentResolver.openInputStream(uri)
            ?: throw IllegalStateException("Cannot open selected PDF.")
        input.use { source ->
            target.outputStream().use { destination ->
                source.copyTo(destination)
            }
        }

        return mapOf(
            "fileName" to displayName,
            "filePath" to target.absolutePath,
            "mimeType" to mimeType,
            "fileType" to "pdf"
        )
    }

    private fun queryDisplayName(uri: Uri): String {
        contentResolver.query(uri, null, null, null, null)?.use { cursor ->
            val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            if (nameIndex >= 0 && cursor.moveToFirst()) {
                val name = cursor.getString(nameIndex)
                if (!name.isNullOrBlank()) return name
            }
        }
        return "document_${System.currentTimeMillis()}.pdf"
    }

    private fun sanitizeFileName(name: String): String {
        val cleaned = name
            .replace(Regex("[\\\\/:*?\"<>|]"), "_")
            .replace(Regex("\\s+"), "_")
            .trim('_')
        return cleaned.ifBlank { "document_${System.currentTimeMillis()}.pdf" }
    }
}
