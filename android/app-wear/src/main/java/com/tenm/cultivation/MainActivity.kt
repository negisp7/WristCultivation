package com.tenm.cultivation

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.viewModels
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import com.tenm.cultivation.ui.WearAppScreen

class MainActivity : ComponentActivity() {
    private val viewModel: WearAppViewModel by viewModels {
        WearAppViewModel.Factory(applicationContext)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setContent {
            androidx.compose.foundation.layout.Box(
                modifier = Modifier
                    .fillMaxSize()
                    .background(Color.Black),
            ) {
                WearAppScreen(viewModel = viewModel)
            }
        }
    }
}
