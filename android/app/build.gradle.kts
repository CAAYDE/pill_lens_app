import java.util.Base64

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// flutter가 --dart-define / --dart-define-from-file 값을 base64로 넘겨주는 것을 풀어서
// 매니페스트 placeholder에 쓴다. 키를 소스에 넣지 않기 위함.
val dartDefines: Map<String, String> =
    (project.findProperty("dart-defines") as String?)
        ?.split(",")
        ?.associate { entry ->
            val decoded = String(Base64.getDecoder().decode(entry))
            val idx = decoded.indexOf("=")
            if (idx < 0) {
                decoded to ""
            } else {
                decoded.substring(0, idx) to decoded.substring(idx + 1)
            }
        } ?: emptyMap()

android {
    namespace = "com.byebyebandman.pilllens"
    // SDK 버전은 Flutter 기본값 대신 숫자로 고정한다 (docs/claude/05-dev-env.md §1).
    compileSdk = 36
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.byebyebandman.pilllens"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = 24
        targetSdk = 36
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["kakaoNativeAppKey"] = dartDefines["KAKAO_NATIVE_APP_KEY"] ?: ""
        manifestPlaceholders["naverClientId"] = dartDefines["NAVER_CLIENT_ID"] ?: ""
        manifestPlaceholders["naverClientSecret"] = dartDefines["NAVER_CLIENT_SECRET"] ?: ""
        manifestPlaceholders["naverClientName"] = dartDefines["NAVER_CLIENT_NAME"] ?: ""
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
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
    // Keep in sync with tesseract_ocr's Android engine.
    implementation("cz.adaptech.tesseract4android:tesseract4android:4.8.0")
    implementation("com.google.mlkit:text-recognition-korean:16.0.1")
}
