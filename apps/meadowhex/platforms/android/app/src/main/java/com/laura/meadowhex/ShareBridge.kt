package com.laura.meadowhex

import android.app.Activity
import android.content.Intent
import android.graphics.BitmapFactory
import android.util.Base64
import androidx.core.content.FileProvider
import java.io.File

object ShareBridge {
    fun send(activity:Activity,data:String) {
        require(data.startsWith("data:image/png;base64,"))
        val blob=Base64.decode(data.substringAfter(','),Base64.DEFAULT)
        val options=BitmapFactory.Options().apply { inJustDecodeBounds=true }
        BitmapFactory.decodeByteArray(blob,0,blob.size,options)
        require(options.outWidth==1080 && options.outHeight==1350 && options.outMimeType=="image/png")
        val folder=File(activity.cacheDir,"postcards").apply { mkdirs() }
        val file=File(folder,"MeadowHex.png").apply { writeBytes(blob) }
        val url=FileProvider.getUriForFile(activity,activity.packageName+".share",file)
        val send=Intent(Intent.ACTION_SEND).apply {
            type="image/png"
            putExtra(Intent.EXTRA_STREAM,url)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        activity.startActivity(Intent.createChooser(send,null))
    }
}
