plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}
val tap = providers.gradleProperty("target").orNull == "taptap_io"
val web = if (tap) "taptap_io" else "android"
fun env(key: String) = System.getenv(key).orEmpty()

android {
    namespace = "com.laura.meadowhex"
    compileSdk = 35
    defaultConfig {
        applicationId = "com.laura.meadowhex"
        minSdk = 26
        targetSdk = 35
        versionCode = env("GITHUB_RUN_NUMBER").toIntOrNull() ?: 1
        versionName = "1.0.0"
        ndk { abiFilters += "arm64-v8a" }
        if (tap) {
            buildConfigField("String","TAP_ID","\""+env("TAPTAP_CLIENT_ID")+"\"")
            buildConfigField("String","TAP_TOKEN","\""+env("TAPTAP_CLIENT_TOKEN")+"\"")
        }
    }
    buildFeatures { buildConfig = true }
    sourceSets {
        getByName("main").assets.srcDir("../../../dist/"+web)
        getByName("release").apply {
            if (tap) manifest.srcFile("../../taptap-io/AndroidManifest.xml")
        }
        getByName("debug").apply {
            if (tap) manifest.srcFile("../../taptap-io/AndroidManifest.xml")
        }
        getByName("main").java.srcDir(if (tap) "../../taptap-io/src" else "src/play/java")
    }
    signingConfigs {
        create("distribution") {
            if (env("ANDROID_KEYSTORE_PATH").isNotBlank()) {
                storeFile = file(env("ANDROID_KEYSTORE_PATH"))
                storePassword = env("ANDROID_KEYSTORE_PASSWORD")
                keyAlias = env("ANDROID_KEYSTORE_ALIAS")
                keyPassword = env("ANDROID_KEYSTORE_KEY_PASSWORD")
                enableV2Signing = true
            }
        }
    }
    buildTypes {
        release {
            if (env("ANDROID_KEYSTORE_PATH").isNotBlank()) signingConfig = signingConfigs.getByName("distribution")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}
dependencies {
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("androidx.webkit:webkit:1.12.1")
    if (tap) {
        implementation("com.taptap.sdk:tap-core:4.10.1")
        implementation(env("TAPTAP_PAYMENT_MODULE").ifEmpty { "com.taptap.sdk:tap-payments" } + ":4.10.1")
        configurations.all { exclude(group = "com.android.billingclient") }
    } else {
        implementation("com.android.billingclient:billing:7.1.1")
        implementation("com.google.android.play:review:2.0.2")
    }
}
