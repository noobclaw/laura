plugins {
    id("com.android.application") version "8.9.2"
    id("org.jetbrains.kotlin.android") version "2.1.20"
}
val tap = project.findProperty("target") == "taptap_io"
val platform = if(tap) "taptap_io" else "android"
fun env(k:String) = System.getenv(k).orEmpty()
android {
    namespace="com.laura.pegburst"
    compileSdk=35
    defaultConfig {
        applicationId="com.laura.pegburst"
        minSdk=26
        targetSdk=35
        versionCode=env("VERSION_CODE").toIntOrNull() ?: 1
        versionName="1.2.0"
        for (k in listOf("TAPTAP_CLIENT_ID","TAPTAP_CLIENT_TOKEN")) {
            buildConfigField("String",k,"\""+(if(tap) env(k) else "")+"\"")
        }
    }
    buildFeatures { buildConfig=true }
    sourceSets.getByName("main") {
        assets.srcDir("../../../dist/$platform/web")
        java.srcDir("src/$platform/java")
    }
    sourceSets.getByName("release") {
        if(tap) manifest.srcFile("src/taptap_io/AndroidManifest.xml")
    }
    sourceSets.getByName("debug") {
        if(tap) manifest.srcFile("src/taptap_io/AndroidManifest.xml")
    }
    compileOptions {
        sourceCompatibility=JavaVersion.VERSION_17
        targetCompatibility=JavaVersion.VERSION_17
    }
    kotlinOptions { jvmTarget="17" }
    if(env("SIGNING_PATH").isNotBlank()){
        signingConfigs.create("distribution"){
            storeFile=file(env("SIGNING_PATH"))
            storePassword=env("SIGNING_PASSWORD")
            keyAlias=env("SIGNING_ALIAS")
            keyPassword=env("SIGNING_KEY_PASSWORD")
            enableV2Signing=true
        }
        buildTypes.getByName("release").signingConfig=signingConfigs.getByName("distribution")
    }
}
dependencies {
    implementation("androidx.webkit:webkit:1.12.1")
    implementation("androidx.core:core-ktx:1.15.0")
    if(tap){
        implementation("com.taptap.sdk:tap-core:4.10.1")
        implementation("com.taptap.sdk:tap-payments:4.10.1")
    } else {
        implementation("com.android.billingclient:billing:7.1.1")
        implementation("com.google.android.play:review:2.0.2")
    }
}
