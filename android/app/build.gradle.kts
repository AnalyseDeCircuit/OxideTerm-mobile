import org.gradle.api.artifacts.component.ModuleComponentIdentifier

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.oxideterm.oxideterm_mobile"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.oxideterm.oxideterm_mobile"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    // Release APKs are signed separately with the protected distribution key.
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    implementation("androidx.activity:activity:1.8.1")
}

val nativeNotices = rootProject.file("../assets/licenses/android/components.txt")
val verifyAndroidNotices = tasks.register("verifyAndroidNotices") {
    inputs.file(nativeNotices)
    doLast {
        val artifacts = configurations.getByName("releaseRuntimeClasspath").incoming.artifactView {
            componentFilter { it is ModuleComponentIdentifier && it.group != "io.flutter" }
        }.artifacts.artifacts
        val actual = artifacts
            .filter { it.file.extension in listOf("aar", "jar") }
            .mapNotNull { it.id.componentIdentifier as? ModuleComponentIdentifier }
            .map { "${it.group}:${it.module}:${it.version}" }
            .toSet()
        val documented = nativeNotices.readLines()
            .filter { it.isNotBlank() && !it.startsWith('#') }
            .map { it.substringBefore(' ') }
            .toSet()
        check(actual == documented) {
            "Update Android third-party notices. Missing: ${(actual - documented).sorted()}; stale: ${(documented - actual).sorted()}"
        }
    }
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(verifyAndroidNotices)
}
