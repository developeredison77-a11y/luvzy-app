import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val releaseProperties = Properties()
val releasePropertiesFile = rootProject.file("key.properties")
if (releasePropertiesFile.exists()) {
    releasePropertiesFile.inputStream().use { releaseProperties.load(it) }
}
val releaseKeys = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
val releaseSigningReady = releaseKeys.all { !releaseProperties.getProperty(it).isNullOrBlank() }
val releaseApplicationId = providers.environmentVariable("LUVZY_ANDROID_APPLICATION_ID").orNull

android {
    namespace = "com.luvzy.luvzy_app"
    compileSdk = 36
    ndkVersion = "27.0.12077973"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    buildFeatures {
        buildConfig = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_11.toString()
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = releaseApplicationId ?: "com.luvzy.luvzy_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = 36
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (releaseSigningReady) {
            create("production") {
                storeFile = rootProject.file(releaseProperties.getProperty("storeFile"))
                storePassword = releaseProperties.getProperty("storePassword")
                keyAlias = releaseProperties.getProperty("keyAlias")
                keyPassword = releaseProperties.getProperty("keyPassword")
            }
        }
    }

    // APK size: compress native libs inside the APK (libs are extracted at install).
    // Flutter ships no x86 release engine, so x86 devices cannot run the app; drop Agora's x86 libs.
    // The 11 excluded Agora extensions are unused by the calling code (audio/video calls only).
    // Re-enable one here if a feature needs it (beauty, virtual background, screen share, etc.).
    packaging {
        jniLibs {
            useLegacyPackaging = true
            excludes += "lib/x86/**"
            excludes += listOf(
                "**/libagora_clear_vision_extension.so",
                "**/libagora_lip_sync_extension.so",
                "**/libagora_spatial_audio_extension.so",
                "**/libagora_segmentation_extension.so",
                "**/libagora_face_capture_extension.so",
                "**/libagora_audio_beauty_extension.so",
                "**/libagora_content_inspect_extension.so",
                "**/libagora_video_quality_analyzer_extension.so",
                "**/libagora_video_av1_encoder_extension.so",
                "**/libagora_face_detection_extension.so",
                "**/libagora_screen_capture_extension.so",
            )
        }
    }

    buildTypes {
        release {
            if (releaseSigningReady) {
                signingConfig = signingConfigs.getByName("production")
            }
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Native FCM service for incoming-call pushes while the Flutter engine is not running.
    implementation(platform("com.google.firebase:firebase-bom:35.2.0"))
    implementation("com.google.firebase:firebase-messaging")
    // Phone number hint (SIM picker) and SMS User Consent: neither needs an SMS permission.
    implementation("com.google.android.gms:play-services-auth:21.4.0")
    implementation("com.google.android.gms:play-services-auth-api-phone:18.2.0")
    // Google Play Billing (one-time coin packs, user choice billing in India); no Flutter plugin.
    implementation("com.android.billingclient:billing:8.3.0")
    testImplementation("junit:junit:4.13.2")
}

// Pin Razorpay Checkout (razorpay_flutter declares 1.6.+) to the audited version so a release is reproducible.
configurations.all {
    resolutionStrategy.force("com.razorpay:checkout:1.6.41")
}

gradle.taskGraph.whenReady {
    if (allTasks.any { it.name.contains("Release", ignoreCase = true) }) {
        check(releaseSigningReady) { "Release signing requires android/key.properties with storeFile, storePassword, keyAlias and keyPassword." }
        check(!releaseApplicationId.isNullOrBlank() && releaseApplicationId != "com.luvzy.luvzy_app") {
            "Set LUVZY_ANDROID_APPLICATION_ID to the owner-approved production application ID."
        }
    }
}
