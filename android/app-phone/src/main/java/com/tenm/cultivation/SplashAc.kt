package com.tenm.cultivation

import android.app.Activity
import android.content.Intent
import android.os.Bundle

class SplashAc : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startActivity(Intent(this, MainActivity::class.java))
        overridePendingTransition(0, 0)
        finish()
    }
}
