package tn.viralfactory.viral_factory

import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Bundle
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    /**
     * Sans application capable de répondre, Android lève une exception et
     * envoie aussi un résultat « annulé ». image_picker répond alors deux fois,
     * ce qui ferme l'application : seul le résultat « annulé » est gardé.
     */
    override fun startActivityForResult(intent: Intent, requestCode: Int, options: Bundle?) {
        try {
            super.startActivityForResult(intent, requestCode, options)
        } catch (_: ActivityNotFoundException) {
            Toast.makeText(this, R.string.no_app_for_action, Toast.LENGTH_LONG).show()
        }
    }
}
