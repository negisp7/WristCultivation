package com.tenm.cultivation

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.material3.Surface
import androidx.compose.ui.graphics.Color
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsControllerCompat
import com.tenm.cultivation.network.NetworkManager
import com.tenm.cultivation.ui.PhoneAppScreen

class MainActivity : ComponentActivity() {
    private val viewModel: PhoneAppViewModel by viewModels {
        PhoneAppViewModel.Factory(applicationContext)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.statusBarColor = android.graphics.Color.TRANSPARENT
        window.navigationBarColor = android.graphics.Color.TRANSPARENT
        WindowInsetsControllerCompat(window, window.decorView).isAppearanceLightStatusBars = false
        setContent {
            Surface(color = Color(0xFF0D1011)) {
                PhoneAppScreen(viewModel = viewModel)
            }
        }
    }

    override fun onStart() {
        super.onStart()
        // Report on every foreground entry: cold launch and background -> foreground.
        NetworkManager.reportAppActivation(applicationContext)
    }
}
