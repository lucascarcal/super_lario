import java.io.File

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.lucascarcal.super_lario"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.lucascarcal.super_lario"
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

val flutterProjectRoot = rootProject.projectDir.parentFile.canonicalFile.toPath()
val flutterExcludedRoots =
    listOf(
        rootProject.projectDir.parentFile.resolve("build").canonicalFile.toPath(),
        rootProject.projectDir.canonicalFile.toPath(),
    )

tasks.configureEach {
    if (name.startsWith("compileFlutterBuild")) {
        val variant = name.removePrefix("compileFlutterBuild").replaceFirstChar { it.lowercase() }
        val dependenciesFile =
            layout.buildDirectory
                .file("intermediates/flutter/$variant/flutter_build.d")
                .get()
                .asFile

        doLast {
            if (dependenciesFile.isFile) {
                val contents = dependenciesFile.readText()
                val separator = contents.indexOf(": ")
                if (separator < 0) {
                    throw GradleException("Invalid Flutter dependency file: $dependenciesFile")
                }

                val inputFiles =
                    Regex("""(\\ |\S)+""")
                        .findAll(contents.substring(separator + 2))
                        .map { it.value }
                        .filter { input ->
                            val path = File(input.replace("\\ ", " ")).canonicalFile.toPath()
                            path != flutterProjectRoot && flutterExcludedRoots.none(path::startsWith)
                        }
                        .joinToString(" ")

                dependenciesFile.writeText(contents.substring(0, separator + 2) + inputFiles)
            }
        }
    }
}
