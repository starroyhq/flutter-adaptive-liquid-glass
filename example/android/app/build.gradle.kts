plugins {
    id("com.android.application")
    // Apply Flutter after the Android plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "dev.starroyhq.flutterAdaptiveLiquidGlass.example"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "dev.starroyhq.flutterAdaptiveLiquidGlass.example"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    constraints {
        // Flutter 3.41's integration_test requests Espresso 3.2. Its core and
        // idling-resource share a namespace, which AGP 9 rejects. Match 3.50
        // when that test dependency is present.
        implementation("androidx.test.espresso:espresso-core:3.3.0")
    }
}
