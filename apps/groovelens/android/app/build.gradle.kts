import java.nio.file.Files
import java.security.KeyStore
import java.security.Signature
import java.security.cert.X509Certificate
import java.util.Base64

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

fun validatedReleaseStore(encoded: String, password: String, alias: String, keyPassword: String): Pair<File, String>? {
    val bytes = try {
        Base64.getDecoder().decode(encoded.filterNot { it.isWhitespace() })
    } catch (_: IllegalArgumentException) {
        return null
    }
    val file = Files.createTempFile("groovelens-release-", ".keystore").toFile()
    file.deleteOnExit()
    try {
        file.writeBytes(bytes)
        val store = KeyStore.getInstance(file, password.toCharArray())
        val entry = store.getEntry(alias, KeyStore.PasswordProtection(keyPassword.toCharArray())) as KeyStore.PrivateKeyEntry
        val chain = entry.certificateChain.map { it as X509Certificate }
        val leaf = chain.first()
        chain.forEach { it.checkValidity() }
        chain.zipWithNext().forEach { (cert, issuer) -> cert.verify(issuer.publicKey) }

        // Prove that the leaf certificate belongs to the recovered signing key.
        val algorithm = when (entry.privateKey.algorithm) {
            "RSA" -> "SHA256withRSA"
            "EC" -> "SHA256withECDSA"
            "DSA" -> "SHA256withDSA"
            else -> throw IllegalArgumentException("Unsupported Android signing key")
        }
        val signature = Signature.getInstance(algorithm)
        signature.initSign(entry.privateKey)
        signature.update(leaf.encoded)
        val proof = signature.sign()
        signature.initVerify(leaf.publicKey)
        signature.update(leaf.encoded)
        require(signature.verify(proof))
        return file to store.type
    } catch (_: Exception) {
        file.delete()
        return null
    }
}

android {
    namespace = "com.noobclaw.groovelens"
    compileSdk = 35
    defaultConfig {
        applicationId = "com.noobclaw.groovelens"
        minSdk = 26
        targetSdk = 35
        versionCode = providers.gradleProperty("versionCode").getOrElse("1").toInt()
        versionName = "1.0"
    }
    signingConfigs {
        val encoded = providers.environmentVariable("ANDROID_KEYSTORE_BASE64").orNull
        val password = providers.environmentVariable("ANDROID_KEYSTORE_PASSWORD").orNull
        val alias = providers.environmentVariable("ANDROID_KEY_ALIAS").orNull
        val privateKeyPassword = providers.environmentVariable("ANDROID_KEY_PASSWORD").orNull
        if (!encoded.isNullOrBlank() && !password.isNullOrEmpty() && !alias.isNullOrBlank() && !privateKeyPassword.isNullOrEmpty()) {
            val store = validatedReleaseStore(encoded, password, alias, privateKeyPassword)
            if (store != null) {
                create("release") {
                    storeFile = store.first
                    storeType = store.second
                    storePassword = password
                    keyAlias = alias
                    keyPassword = privateKeyPassword
                }
            } else {
                logger.warn("Release signing credentials failed validation. Using the debug signing key.")
            }
        }
    }
    buildTypes {
        getByName("release") {
            signingConfig = signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
        }
    }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget = "17" }
    buildFeatures { compose = true; buildConfig = true }
}
dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.10.01"))
    implementation("androidx.activity:activity-compose:1.9.3")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.lifecycle:lifecycle-viewmodel-ktx:2.8.7")
    implementation("com.android.billingclient:billing-ktx:7.1.1")
    implementation("com.google.android.play:review-ktx:2.0.2")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.jetbrains.kotlinx:kotlinx-coroutines-test:1.8.1")
}
