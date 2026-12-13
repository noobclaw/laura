import java.util.Properties

plugins {
    id("com.android.application") version "8.9.2"
    id("org.jetbrains.kotlin.android") version "2.1.20"
    id("org.jetbrains.kotlin.plugin.compose") version "2.1.20"
}
android {
    namespace = "com.laura.piperule"
    compileSdk = 36
    defaultConfig {
        applicationId = "com.laura.piperule"
        minSdk = 26
        targetSdk = 36
        versionCode = 2
        versionName = "1.0.0"
    }
    val keyPropertiesFile = rootProject.file("key.properties")
    val releaseSigning = if (keyPropertiesFile.isFile) {
        val keys = Properties().apply {
            keyPropertiesFile.inputStream().use { load(it) }
        }
        signingConfigs.create("release") {
            storeFile = rootProject.file(keys.getProperty("storeFile"))
            storePassword = keys.getProperty("storePassword")
            keyAlias = keys.getProperty("keyAlias")
            keyPassword = keys.getProperty("keyPassword")
        }
    } else {
        signingConfigs.getByName("debug")
    }
    buildTypes.getByName("release") {
        signingConfig = releaseSigning
    }
    buildFeatures { compose = true }
    // Every in-app language must be available on the first offline launch.
    bundle { language { enableSplit = false } }
    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
    sourceSets["main"].assets.srcDir(layout.buildDirectory.dir("catalog"))
    sourceSets["test"].resources.srcDir("../../shared-spec")
}
val copySpecs by tasks.registering(Copy::class) {
    from("../../shared-spec/asme_pipe_specs.json")
    into(layout.buildDirectory.dir("catalog"))
}
tasks.named("preBuild").configure { dependsOn(copySpecs) }
dependencies {
    implementation(platform("androidx.compose:compose-bom:2025.04.01"))
    implementation("androidx.activity:activity-compose:1.10.1")
    implementation("androidx.compose.material3:material3")
    implementation("androidx.compose.material:material-icons-core")
    implementation("com.android.billingclient:billing:8.0.0")
    testImplementation("junit:junit:4.13.2")
    testImplementation("org.json:json:20250107")
}
