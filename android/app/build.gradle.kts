import java.io.FileInputStream
import java.util.Base64
import java.util.Properties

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

// How this build is published: --dart-define=UPDATE_CHANNEL=apk|play. Without
// it an APK counts as "apk", so a local build behaves like the published one.
// Flutter hands the defines over as a comma-separated list of base64 strings.
// The same define decides in Dart whether the app looks for updates, so the
// permission and the code that needs it cannot drift apart.
val updateChannel = (project.findProperty("dart-defines") as String?).orEmpty()
    .split(",")
    .filter { it.isNotEmpty() }
    .map { String(Base64.getDecoder().decode(it)) }
    .firstOrNull { it.startsWith("UPDATE_CHANNEL=") }
    ?.substringAfter("=")

// A bundle goes to Google Play, and Play allows no update check of our own.
// Nobody notices a forgotten define there before the review does, hence no
// default but a refusal.
if (updateChannel != "play" &&
    gradle.startParameter.taskNames.any { it.substringAfterLast(":").startsWith("bundle") }
) {
    throw GradleException(
        "An app bundle is meant for Google Play. Build it with: " +
        "flutter build appbundle --release --dart-define=UPDATE_CHANNEL=play"
    )
}

android {
    namespace = "com.perfusioncalc"

    // INTERNET for the update check. The version for Google Play requests no
    // permission at all.
    if (updateChannel != "play") {
        sourceSets.getByName("release").manifest.srcFile("src/apk/AndroidManifest.xml")
    }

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
