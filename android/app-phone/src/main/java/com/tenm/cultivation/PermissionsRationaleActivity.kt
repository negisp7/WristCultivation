package com.tenm.cultivation

import android.app.Activity
import android.os.Bundle
import android.widget.TextView

/**
 * Entry for Health Connect privacy policy/rationale intents.
 * A lightweight screen is enough for provider-side intent validation.
 */
class PermissionsRationaleActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val text = TextView(this).apply {
            text =
                "本应用会读取步数、活动消耗、睡眠数据，用于计算机缘加成，不会用于与修仙功能无关的用途。"
            textSize = 16f
            setPadding(48, 96, 48, 48)
        }
        setContentView(text)
    }
}
