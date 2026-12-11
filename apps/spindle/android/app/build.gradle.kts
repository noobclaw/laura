import java.nio.file.Files
import java.security.KeyStore
import java.security.Signature
import java.security.cert.X509Certificate
import java.util.Base64

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
    id("org.jetbrains.kotlin.plugin.serialization")
}

fun validatedReleaseStore(encoded: String, storePass: String, alias: String, keyPass: String): Pair<File, String>? {
    if (listOf(encoded, storePass, alias, keyPass).any { it.isBlank() }) return null

    var temporaryStore: File? = null
    return try {
        val bytes = Base64.getDecoder().decode(encoded.filterNot { it.isWhitespace() })
        val file = Files.createTempFile("spindle-release-", ".keystore").toFile()
        temporaryStore = file
        file.deleteOnExit()
        file.writeBytes(bytes)
        val store = KeyStore.getInstance(file, storePass.toCharArray())
        val entry = store.getEntry(alias, KeyStore.PasswordProtection(keyPass.toCharArray()))
        require(entry is KeyStore.PrivateKeyEntry)
        val chain = entry.certificateChain.map { it as X509Certificate }
        chain.forEach { it.checkValidity() }
        for ((child, issuer) in chain.zipWithNext()) {
            require(child.issuerX500Principal == issuer.subjectX500Principal)
            child.verify(issuer.publicKey)
        }

        // Prove that the selected private key matches the leaf certificate.
        val algorithm = when (entry.privateKey.algorithm) {
            "RSA" -> "SHA256withRSA"
            "EC" -> "SHA256withECDSA"
            "DSA" -> "SHA256withDSA"
            else -> error("Unsupported Android signing key")
        }
        val signature = Signature.getInstance(algorithm)
        val probe = "Spindle Android signing check".toByteArray()
        signature.initSign(entry.privateKey)
        signature.update(probe)
        val signed = signature.sign()
        signature.initVerify(chain.first().publicKey)
        signature.update(probe)
        require(signature.verify(signed))
        file to store.type
    } catch (invalidStore: Exception) {
        temporaryStore?.delete()
        logger.warn("Release signing credentials failed validation. Using the debug signing key.")
        null
    }
}

android {
    namespace = "com.laura.spindle"
    compileSdk = 35
    defaultConfig {
        applicationId = "com.laura.spindle"
        minSdk = 26
        targetSdk = 35
        versionCode = providers.gradleProperty("versionCode").map { it.toInt() }.getOrElse(1)
        versionName = "1.0"
    }
    val encodedStore = providers.environmentVariable("ANDROID_KEYSTORE_BASE64").getOrElse("")
    val storePass = providers.environmentVariable("ANDROID_KEYSTORE_PASSWORD").getOrElse("")
    val alias = providers.environmentVariable("ANDROID_KEY_ALIAS").getOrElse("")
    val keyPass = providers.environmentVariable("ANDROID_KEY_PASSWORD").getOrElse("")
    val releaseStore = validatedReleaseStore(encodedStore, storePass, alias, keyPass)
    val releaseSigning = releaseStore?.let { (file, type) ->
        signingConfigs.create("release") {
            storeFile = file
            storeType = type
            storePassword = storePass
            keyAlias = alias
            keyPassword = keyPass
        }
    } ?: signingConfigs.getByName("debug")
    buildTypes.getByName("release") {
        signingConfig = releaseSigning
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    buildFeatures {
        compose = true
        buildConfig = true
    }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.10.01"))
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-extended")
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")
    implementation("org.jetbrains.kotlinx:kotlinx-serialization-json:1.7.3")
    implementation("com.android.billingclient:billing-ktx:7.1.1")
    implementation("com.google.android.play:review-ktx:2.0.2")
    implementation("com.squareup.okhttp3:okhttp:4.12.0")
    testImplementation("junit:junit:4.13.2")
}
