import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// CI writes android/key.properties + the keystore from repo secrets.
// Absent locally → release falls back to debug signing so `flutter run --release` still works.
val keystoreProperties = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "com.laura.spinmower"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Same id as the App Store build (com.laura.<game>).
        applicationId = "com.laura.spinmower"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    if (keystoreProperties.isNotEmpty()) {
        signingConfigs {
            create("release") {
                storeFile = rootProject.file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystoreProperties.isNotEmpty()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

dependencies {
    // FileProvider for sharing the result card (MainActivity.share).
    implementation("androidx.core:core:1.13.1")
}

// TapTap international (taptap.io) build: `flutter build apk` with ORG_GRADLE_PROJECT_tapio=true adds TapTap Payments
// and src/tapio/java (TapIapBridge). Without it no TapTap code is compiled.
val tapio = (findProperty("tapio") as String?) == "true"
if (tapio) {
    android.sourceSets.getByName("main").java.srcDir("src/tapio/java")
    android.buildTypes.getByName("release").proguardFile(file("tapio-rules.pro"))
    dependencies {
        implementation("com.taptap.sdk:tap-core:4.10.1")
        implementation("com.taptap.android.payment:iap:4.10.1")
        implementation("com.taptap.android.payment:base:4.10.1")
        implementation("com.taptap.android.payment:stripe:4.10.1")
        implementation("com.taptap.android.payment:braintree:4.10.1")
        implementation("com.taptap.android.payment:alipay:4.10.1")
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
