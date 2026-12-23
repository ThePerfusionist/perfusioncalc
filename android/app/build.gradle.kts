import java.util.Properties
import java.io.FileInputStream

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Load signing config from android/key.properties (if present)
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

android {
    namespace = "com.perfusioncalc"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.perfusioncalc"
        // Android 7.0 (API 24), Flutter's own default at the time of writing.
        // Taking the maximum follows Flutter upwards but never below 24.
        minSdk = maxOf(24, flutter.minSdkVersion)
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            // Without key.properties the release build used to fall back
            // silently to the debug key. A debug-signed APK under the
            // release name looks genuine, can be sideloaded, and can never
            // be replaced by a correctly signed update. release.yml
            // therefore sets PERFUSIONCALC_REQUIRE_RELEASE_SIGNING=true;
            // the build then aborts instead of degrading. Local builds
            // without the variable behave unchanged.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                if (System.getenv("PERFUSIONCALC_REQUIRE_RELEASE_SIGNING") == "true") {
                    throw GradleException(
                        "Release signing required but android/key.properties is missing. " +
                        "Refusing to fall back to the debug key."
                    )
                }
                signingConfigs.getByName("debug")
            }
            // No project-specific keep rules at present, see the file.
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

// Built-in Kotlin (gradle.properties) has no android { kotlinOptions { } };
// the compiler options sit in this top-level block, as in Flutter's 3.50
// app template and its built-in Kotlin migration guide.
kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
