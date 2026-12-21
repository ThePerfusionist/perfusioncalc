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
    // flutter_local_notifications 23 is built against API 37; Flutter 3.50
    // still defaults to 36. maxOf() keeps a later Flutter default if it
    // rises past 37. Only the compile SDK moves: targetSdk (below) stays on
    // Flutter's default, so runtime behaviour on devices does not change.
    compileSdk = maxOf(37, flutter.compileSdkVersion)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications (it uses java.time APIs
        // that need desugaring on older Android API levels).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.perfusioncalc"
        // flutter_local_notifications v21 raised its floor to Android 7.0
        // (API 24). Flutter's own default currently sits at 24 as well, but
        // it is a moving target - taking the maximum keeps the build correct
        // if Flutter ever lowers it, and follows Flutter upwards if it rises.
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
            // R8 strips the generic signatures that Gson's TypeToken needs,
            // which made every SCHEDULED notification crash the app with
            // "Missing type parameter" the moment it fired. proguard-rules.pro
            // keeps those signatures and the plugin's model classes.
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

dependencies {
    // Needed for flutter_local_notifications' java.time usage on older APIs.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
