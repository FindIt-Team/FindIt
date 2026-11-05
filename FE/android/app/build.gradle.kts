import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseKeyFile = rootProject.file("key.properties")
val releaseKeys = Properties().apply {
    if (releaseKeyFile.exists()) releaseKeyFile.inputStream().use { load(it) }
}
val hasReleaseKeys = releaseKeyFile.exists()
val requireReleaseSigning = providers.gradleProperty("findit.requireReleaseSigning")
    .map(String::toBoolean).getOrElse(false)
if (requireReleaseSigning && !hasReleaseKeys) {
    throw GradleException("정식 배포 서명이 필요합니다. android/key.properties를 설정하세요.")
}
fun releaseKey(name: String): String = releaseKeys.getProperty(name)
    ?.takeIf { it.isNotBlank() }
    ?: throw GradleException("android/key.properties의 $name 값을 설정하세요.")

android {
    namespace = "com.example.findit"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }


    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.findit"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (hasReleaseKeys) {
            create("release") {
                storeFile = rootProject.file(releaseKey("storeFile"))
                storePassword = releaseKey("storePassword")
                keyAlias = releaseKey("keyAlias")
                keyPassword = releaseKey("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Test APKs keep the existing certificate until a release key is configured.
            signingConfig = signingConfigs.getByName(if (hasReleaseKeys) "release" else "debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

flutter {
    source = "../.."
}
