plugins {
    id("com.android.application") version "8.9.2"
    id("org.jetbrains.kotlin.android") version "2.1.20"
}
val tap = project.findProperty("target") == "taptap_io"
val channel = if (tap) "taptap_io" else "android"
val keystore = System.getenv("KEYSTORE_FILE")
android {
    namespace = "com.laura.cluegrid"
    compileSdk = 35
    defaultConfig {
        applicationId = "com.laura.cluegrid"
        versionCode = System.getenv("BUILD_NUMBER")?.toIntOrNull() ?: 1
        versionName = "1.0.0"
        minSdk = 26
        targetSdk = 35
        for (key in listOf("TAPTAP_CLIENT_ID","TAPTAP_CLIENT_TOKEN")) {
            buildConfigField("String",key,"\""+(System.getenv(key) ?: "")+"\"")
        }
    }
    buildFeatures { buildConfig = true }
    sourceSets.getByName("main") {
        java.srcDir("src/$channel/java")
        assets.srcDir("../../../dist/$channel/web")
        if (tap) manifest.srcFile("src/taptap_io/AndroidManifest.xml")
    }
    if (!keystore.isNullOrEmpty()) {
        signingConfigs.create("studio") {
            storeFile = file(keystore)
            storePassword = System.getenv("KEYSTORE_PASSWORD")
            keyAlias = System.getenv("KEY_ALIAS")
            keyPassword = System.getenv("KEY_PASSWORD")
            enableV2Signing = true
        }
        buildTypes.getByName("release").signingConfig = signingConfigs.getByName("studio")
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}
dependencies {
    implementation("androidx.core:core-ktx:1.15.0")
    if (tap) {
        implementation("com.taptap.sdk:tap-core:4.10.1")
        implementation("com.taptap.sdk:tap-payments:4.10.1")
    } else {
        implementation("com.android.billingclient:billing:7.1.1")
        implementation("com.google.android.play:review:2.0.2")
    }
}
