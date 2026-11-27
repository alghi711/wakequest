package com.wakequest.wakequest

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import androidx.core.content.ContextCompat

/**
 * Local offline camera & vision capability helper for QR scanning and
 * on-device Photo Recognition (zero cloud / network dependency).
 */
object CameraVisionBridge {
    fun hasCameraHardware(context: Context): Boolean {
        return context.packageManager.hasSystemFeature(PackageManager.FEATURE_CAMERA_ANY)
    }

    fun isCameraPermissionGranted(context: Context): Boolean {
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.CAMERA
        ) == PackageManager.PERMISSION_GRANTED
    }

    fun getCameraAvailability(context: Context): Map<String, Any> {
        val hardware = hasCameraHardware(context)
        val granted = isCameraPermissionGranted(context)
        return mapOf(
            "hasCameraHardware" to hardware,
            "cameraPermissionGranted" to granted,
            "readyForLocalScan" to (hardware && granted),
            "offlineOnly" to true
        )
    }

    fun matchQrPayload(scanned: String, expected: String): Map<String, Any?> {
        val cleanScanned = scanned.trim()
        val cleanExpected = expected.trim()
        val matched = cleanExpected.isNotEmpty() && cleanScanned == cleanExpected
        val errorType = when {
            cleanExpected.isEmpty() -> "NO_TARGET_REGISTERED"
            cleanScanned.isEmpty() -> "EMPTY_SCAN"
            !matched -> "QR_MISMATCH"
            else -> null
        }
        return mapOf(
            "matched" to matched,
            "scannedValue" to cleanScanned,
            "expectedValue" to cleanExpected,
            "errorType" to errorType
        )
    }

    fun classifyLocalImageMetadata(imagePath: String, modelKey: String): Map<String, Any> {
        val hasPath = imagePath.trim().isNotEmpty()
        return mapOf(
            "processedLocally" to hasPath,
            "offlineOnly" to true,
            "modelKey" to modelKey.ifBlank { "mlkit_default" },
            "candidates" to emptyList<Map<String, Any>>()
        )
    }
}
