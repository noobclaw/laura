pluginManagement {
    repositories { google(); mavenCentral(); gradlePluginPortal() }
}
dependencyResolutionManagement {
    repositories {
        google()
        mavenCentral()
        maven("https://maven.tapapis.com/repository/maven-public/") {
            content { includeGroupByRegex("com[.]taptap.*") }
        }
    }
}
rootProject.name = "ClueGrid"
include(":app")
