plugins {
    id("com.android.application") version "8.9.2"
    id("org.jetbrains.kotlin.android") version "2.1.20"
    id("org.jetbrains.kotlin.plugin.compose") version "2.1.20"
}
android {
    namespace = "com.laura.decktakeoff"
    compileSdk = 36
    defaultConfig {
        applicationId = "com.laura.decktakeoff"
        minSdk = 26
        targetSdk = 36
        versionCode = 1
        versionName = "1.0"
    }
    // CI signs the final bundle with jarsigner and checks META-INF/UPLOAD.RSA.
    listOf("debug","release").forEach { sourceSets[it].manifest.srcFile("src/permissions.xml") }
    buildFeatures { compose = true }
    // Every in-app language must be available on the first offline launch.
    bundle { language { enableSplit = false } }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    sourceSets["test"].resources.srcDir("../../shared-spec")
}
dependencies {
    implementation(platform("androidx.compose:compose-bom:2025.04.01"))
    implementation("androidx.activity:activity-compose:1.10.1")
    implementation("androidx.compose.material3:material3")
    implementation("com.android.billingclient:billing-ktx:7.1.1")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20250107")
}
