plugins {
    id("com.android.library")
}

android {
    namespace = "com.tenm.cultivation.shared"
    compileSdk = 36

    defaultConfig {
        minSdk = 30
    }

    buildFeatures {
       buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

dependencies {
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-core:1.10.2")
}
