plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.momentlab.share_moment"
    compileSdk = 37
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        applicationId = "com.momentlab.share_moment"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}


dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

// Debug only: `flutter run` always launches .Icon_default, but if another icon
// was selected on the device, that alias is disabled and launch fails with
// "Error type 3". Re-enable it after every debug build (before Flutter launches).
val resetDebugAppIcon by tasks.registering(Exec::class) {
    description = "Re-enables .Icon_default so `flutter run` can launch the app"
    val adb = "${android.sdkDirectory}/platform-tools/adb"
    commandLine(adb, "shell", "pm", "enable", "com.momentlab.share_moment/.Icon_default")
    isIgnoreExitValue = true // no device / app not installed yet → just skip
}

tasks.matching { it.name == "assembleDebug" }.configureEach {
    finalizedBy(resetDebugAppIcon)
}