import java.io.File
import java.security.KeyStore
import java.util.Properties

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

class ReleaseKey(
    val file: File,
    val type: String,
    val storePassword: String,
    val alias: String,
    val keyPassword: String
)

fun loadReleaseKey(propertiesFile: File): ReleaseKey? {
    if (!propertiesFile.isFile) return null
    val properties = Properties()
    return try {
        propertiesFile.bufferedReader().use { properties.load(it) }
        val storePath = properties.getProperty("storeFile")?.takeIf { it.isNotBlank() } ?: return null
        val file = propertiesFile.parentFile.resolve(storePath)
        // Local builds can use all four entries in key.properties. CI keeps passwords in its step environment.
        fun credential(key: String, environment: String) =
            (properties.getProperty(key) ?: providers.environmentVariable(environment).orNull)?.takeIf { it.isNotBlank() }
        val storePassword = credential("storePassword", "ANDROID_KEYSTORE_PASSWORD") ?: return null
        val alias = credential("keyAlias", "ANDROID_KEY_ALIAS") ?: return null
        val keyPassword = credential("keyPassword", "ANDROID_KEY_PASSWORD") ?: return null
        val store = KeyStore.getInstance(file, storePassword.toCharArray())
        val entry = store.getEntry(alias, KeyStore.PasswordProtection(keyPassword.toCharArray()))
        if (entry !is KeyStore.PrivateKeyEntry || entry.certificateChain.isEmpty()) return null
        if (entry.privateKey.algorithm !in setOf("RSA", "EC", "DSA")) return null
        ReleaseKey(file, store.type, storePassword, alias, keyPassword)
    } catch (_: Exception) {
        null
    }
}

val keyProperties = rootProject.file(providers.environmentVariable("ROOTPASS_KEY_PROPERTIES").getOrElse("key.properties"))
val releaseKey = loadReleaseKey(keyProperties)
val requestedVersionCode = providers.gradleProperty("versionCode").getOrElse("1").toIntOrNull()
    ?.takeIf { it in 1..2_100_000_000 }
    ?: throw GradleException("versionCode must be an integer between 1 and 2100000000")

android {
    namespace = "com.laura.rootpass"
    compileSdk = 36
    defaultConfig {
        applicationId = "com.laura.rootpass"
        minSdk = 26
        targetSdk = 36
        versionCode = requestedVersionCode
        versionName = "1.0"
    }
    val releaseSigning = releaseKey?.let { key ->
        signingConfigs.create("release") {
            storeFile = key.file
            storeType = key.type
            storePassword = key.storePassword
            keyAlias = key.alias
            keyPassword = key.keyPassword
        }
    } ?: signingConfigs.getByName("debug").also {
        logger.lifecycle("Rootpass: release signing credentials unavailable or invalid; using debug signing.")
    }
    buildTypes.getByName("release") { signingConfig = releaseSigning }
    buildFeatures { compose = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}
dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.10.01"))
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.core:core-ktx:1.15.0")
    implementation("com.android.billingclient:billing-ktx:8.0.0")
    implementation("com.google.android.play:review-ktx:2.0.2")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.jetbrains.kotlinx:kotlinx-coroutines-test:1.9.0")
}
