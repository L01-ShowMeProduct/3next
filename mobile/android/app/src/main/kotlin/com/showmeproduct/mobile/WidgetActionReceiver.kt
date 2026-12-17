package com.showmeproduct.mobile

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Nhận các nút bấm trên widget (làm mới, hoàn thành việc). Khai báo exported="false" trong manifest,
 * nên chỉ PendingIntent của chính app này gửi tới được. Receiver chỉ làm việc nhanh trên máy
 * (ẩn việc vừa bấm) rồi giao phần gọi mạng cho [WidgetSyncWorker].
 */
class WidgetActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val appContext = context.applicationContext
        when (intent.action) {
            Top3Widget.ACTION_REFRESH -> {
                Top3Widget.renderCached(appContext, Top3Widget.Status.LOADING)
                WidgetSyncWorker.enqueueRefresh(appContext)
            }
            Top3Widget.ACTION_COMPLETE -> {
                val taskId = intent.getStringExtra(Top3Widget.EXTRA_TASK_ID) ?: return
                Top3Widget.hideTaskNow(appContext, taskId)
                WidgetSyncWorker.enqueueComplete(appContext, taskId)
            }
        }
    }
}
