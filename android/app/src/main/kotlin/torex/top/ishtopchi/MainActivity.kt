package torex.top.ishtopchi

import io.flutter.embedding.android.FlutterActivity

import android.app.Activity
import android.content.Intent
import android.graphics.pdf.PdfDocument
import android.text.StaticLayout
import android.text.TextPaint
import android.text.Layout
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var lines = emptyList<String>()

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "ishtopchi/pdf").setMethodCallHandler { call, result ->
            if (call.method != "save") return@setMethodCallHandler result.notImplemented()
            if (pending != null) return@setMethodCallHandler result.error("busy", null, null)
            lines = (call.arguments as List<*>).filterIsInstance<String>()
            pending = result
            try {
                startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/pdf"
                    putExtra(Intent.EXTRA_TITLE, "Ishtopchi-Rezyume.pdf")
                }, 4765)
            } catch (_: Exception) {
                pending = null
                lines = emptyList()
                result.error("picker", null, null)
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != 4765) return super.onActivityResult(requestCode, resultCode, data)
        val result = pending ?: return
        val text = lines
        pending = null
        lines = emptyList()
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) return result.success(false)
        Thread {
            try {
                val doc = PdfDocument()
                try {
                    var index = 1
                    fun page() = doc.startPage(PdfDocument.PageInfo.Builder(595,842,index++).create())
                    var current = page()
                    var y = 48
                    text.forEachIndexed { i, value ->
                        val paint = TextPaint(1).apply {
                            textSize = if (i == 0) 23f else 13f
                            color = 0xff102c53.toInt()
                            isFakeBoldText = i < 2
                        }
                        val layout = StaticLayout(value, paint, 495, Layout.Alignment.ALIGN_NORMAL, 1.25f, 0f, false)
                        for (line in 0 until layout.lineCount) {
                            val top = layout.getLineTop(line)
                            val h = layout.getLineBottom(line) - top
                            if (y + h > 795) {
                                doc.finishPage(current)
                                current = page()
                                y = 48
                            }
                            current.canvas.apply {
                                save()
                                translate(50f, (y-top).toFloat())
                                clipRect(0,top,495,top+h)
                                layout.draw(this)
                                restore()
                            }
                            y += h
                        }
                        y += 12
                    }
                    doc.finishPage(current)
                    requireNotNull(contentResolver.openOutputStream(uri)).use { doc.writeTo(it) }
                } finally { doc.close() }
                runOnUiThread { result.success(true) }
            } catch (_: Exception) {
                runOnUiThread { result.error("pdf", null, null) }
            }
        }.start()
    }
}
