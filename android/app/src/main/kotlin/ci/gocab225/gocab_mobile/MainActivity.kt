package ci.gocab225.gocab_mobile

import android.app.NotificationChannel
import android.app.NotificationManager
import android.net.Uri
import android.os.Build
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.barcode.BarcodeScanning
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Canal des notifications push ; même nom que FCM_ANDROID_CHANNEL_ID sur le serveur.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel("commandes", "Commandes et alertes", NotificationManager.IMPORTANCE_HIGH)
            )
        }
        // Lecture d'une photo de VIN avec ML Kit, sur le téléphone : lignes de texte et codes-barres.
        // Le VIN est cherché côté Dart.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kickas/vin_reader").setMethodCallHandler { call, result ->
            val path = call.argument<String>("path")
            if (call.method != "read" || path == null) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val image = try {
                InputImage.fromFilePath(this, Uri.fromFile(File(path)))
            } catch (e: Exception) {
                result.error("image", "Photo illisible", null)
                return@setMethodCallHandler
            }
            val text = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS).process(image)
            val codes = BarcodeScanning.getClient().process(image)
            Tasks.whenAllComplete(text, codes).addOnCompleteListener {
                val lines = if (text.isSuccessful) text.result.textBlocks.flatMap { b -> b.lines.map { it.text } } else emptyList()
                val barcodes = if (codes.isSuccessful) codes.result.mapNotNull { it.rawValue } else emptyList()
                if (!text.isSuccessful && !codes.isSuccessful) {
                    result.error("mlkit", "Photo illisible", null)
                } else {
                    result.success(mapOf("lines" to lines, "barcodes" to barcodes))
                }
            }
        }
    }
}
