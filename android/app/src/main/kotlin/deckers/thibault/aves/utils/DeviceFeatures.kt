package deckers.thibault.aves.utils

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build

object DeviceFeatures {
    fun supportPictureInPicture(context: Context): Boolean {
        // minimum version for `PictureInPictureParams.Builder#setAutoEnterEnabled`
        val supportPipOnLeave = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
        return supportPipOnLeave && context.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
    }
}