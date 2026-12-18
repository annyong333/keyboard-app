plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

// Builds on GitHub get their version number from the run number; the signing key comes from repository secrets.
val buildNumber = (System.getenv("VERSION_CODE") ?: "1").toInt()
val keystore: String? = System.getenv("KEYSTORE_FILE")

android {
    namespace = "com.annyong.tapkeyboard"
    compileSdk = 34

    defaultConfig {
        applicationId = "com.annyong.tapkeyboard"
        minSdk = 26
        targetSdk = 34
        versionCode = buildNumber
        versionName = "0.1.$buildNumber"
    }

    signingConfigs {
        create("release") {
            if (keystore != null) {
                storeFile = file(keystore)
                storeType = "pkcs12"
                storePassword = System.getenv("KEYSTORE_PASSWORD")
                keyAlias = "tapkeyboard"
                keyPassword = System.getenv("KEYSTORE_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = false
            signingConfig = signingConfigs.getByName(if (keystore != null) "release" else "debug")
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    // The app's screens use Jetpack Compose (the Android counterpart of the iPhone app's SwiftUI); the keyboard itself doesn't.
    buildFeatures { compose = true }
    composeOptions { kotlinCompilerExtensionVersion = "1.5.14" }   // pairs with Kotlin 1.9.24
    testOptions { unitTests.isReturnDefaultValues = true }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.06.00"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.activity:activity-compose:1.9.0")
    implementation("androidx.autofill:autofill:1.1.0")   // the look of password-manager buttons in the keyboard's bar
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20240303")
}
