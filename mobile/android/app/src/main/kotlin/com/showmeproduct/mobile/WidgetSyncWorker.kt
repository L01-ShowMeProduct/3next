package com.showmeproduct.mobile

import android.content.Context
import androidx.work.Data
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequest
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import java.util.concurrent.TimeUnit

/**
 * Gọi API cho widget trong nền. WorkManager cho phép chạy lâu hơn giới hạn 10 giây của
 * broadcast receiver, nên vẫn kịp khi máy chủ miễn phí mất vài chục giây để khởi động.
 */
class WidgetSyncWorker(context: Context, params: WorkerParameters) : Worker(context, params) {

    override fun doWork(): Result {
        val taskId = inputData.getString(KEY_TASK_ID)
        if (taskId != null) {
            Top3Widget.completeAndRefresh(applicationContext, taskId)
        } else {
            Top3Widget.refresh(applicationContext)
        }
        // Lỗi mạng đã được hiện trên widget ("đang ngoại tuyến"); không thử lại tự động
        // để tránh gọi máy chủ liên tục. Người dùng bấm làm mới hoặc chờ chu kỳ cập nhật.
        return Result.success()
    }

    companion object {
        private const val KEY_TASK_ID = "task_id"
        private const val WORK_REFRESH = "widget_refresh"
        private const val WORK_COMPLETE_PREFIX = "widget_complete_"
        private const val WORK_KEEP_ALIVE = "widget_keep_alive"

        fun enqueueRefresh(context: Context) {
            keepSchedulerAlive(context)
            val request = OneTimeWorkRequest.Builder(WidgetSyncWorker::class.java).build()
            // Bấm làm mới nhiều lần liên tiếp chỉ chạy một lần tải mới nhất.
            WorkManager.getInstance(context)
                .enqueueUniqueWork(WORK_REFRESH, ExistingWorkPolicy.REPLACE, request)
        }

        fun enqueueComplete(context: Context, taskId: String) {
            keepSchedulerAlive(context)
            val request = OneTimeWorkRequest.Builder(WidgetSyncWorker::class.java)
                .setInputData(Data.Builder().putString(KEY_TASK_ID, taskId).build())
                .build()
            // Mỗi việc một hàng riêng: bấm hai lần cùng một việc thì chỉ gửi một lần.
            WorkManager.getInstance(context)
                .enqueueUniqueWork(WORK_COMPLETE_PREFIX + taskId, ExistingWorkPolicy.KEEP, request)
        }

        /**
         * Giữ một việc hẹn rất xa để WorkManager không tắt receiver nội bộ của nó.
         * Nếu không, mỗi lần hàng đợi trống, Android bắn lại APPWIDGET_UPDATE cho widget,
         * widget lại xếp việc tải mới, và cứ thế lặp vô hạn (lỗi đã biết khi dùng WorkManager cho widget).
         */
        fun keepSchedulerAlive(context: Context) {
            val request = OneTimeWorkRequest.Builder(WidgetSyncWorker::class.java)
                .setInitialDelay(3650, TimeUnit.DAYS)
                .build()
            WorkManager.getInstance(context)
                .enqueueUniqueWork(WORK_KEEP_ALIVE, ExistingWorkPolicy.KEEP, request)
        }
    }
}
