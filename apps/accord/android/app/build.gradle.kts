import java.nio.file.Files
import java.security.KeyStore
import java.security.PrivateKey
import java.util.Base64

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.kotlin.plugin.serialization")
}

android {
    namespace = "com.noobclaw.accord"
    compileSdk = 36
    defaultConfig {
        applicationId = "com.noobclaw.accord"
        minSdk = 26
        targetSdk = 36
        versionCode = providers.gradleProperty("versionCode").map { it.toInt() }.getOrElse(1)
        versionName = "1.0"
    }
    val encodedStore = providers.environmentVariable("ANDROID_KEYSTORE_BASE64").orNull
    val storePass = providers.environmentVariable("ANDROID_KEYSTORE_PASSWORD").orNull
    val alias = providers.environmentVariable("ANDROID_KEY_ALIAS").orNull
    val keyPass = providers.environmentVariable("ANDROID_KEY_PASSWORD").orNull
    if (!encodedStore.isNullOrBlank() && !storePass.isNullOrEmpty() &&
        !alias.isNullOrBlank() && !keyPass.isNullOrEmpty()) {
        val tempStore = Files.createTempFile("accord-release-", ".keystore").toFile()
        tempStore.deleteOnExit()
        val verifiedType = try {
            tempStore.writeBytes(Base64.getDecoder().decode(encodedStore.filterNot { it.isWhitespace() }))
            val keyStore = KeyStore.getInstance(tempStore, storePass.toCharArray())
            require(keyStore.getKey(alias, keyPass.toCharArray()) is PrivateKey)
            require(!keyStore.getCertificateChain(alias).isNullOrEmpty())
            keyStore.type
        } catch (e: Exception) {
            tempStore.delete()
            logger.warn("Release signing credentials failed validation. Using debug signing.")
            null
        }
        if (verifiedType != null) {
            signingConfigs.create("release") {
                storeFile = tempStore
                storeType = verifiedType
                storePassword = storePass
                keyAlias = alias
                keyPassword = keyPass
            }
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }
    buildFeatures { compose = true; buildConfig = true }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.10.01"))
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.biometric:biometric:1.1.0")
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation("androidx.fragment:fragment-ktx:1.8.5")
    implementation("com.android.billingclient:billing-ktx:8.0.0")
    implementation("com.google.android.play:review-ktx:2.0.2")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.7.3")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.jetbrains.kotlinx:kotlinx-coroutines-test:1.9.0")
}
