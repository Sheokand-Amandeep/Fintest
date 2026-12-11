plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    ndkVersion = "28.2.13676358"
    namespace = "com.fintracker.app"
    compileSdk = 36

    buildFeatures {
        resValues = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }


    defaultConfig {
        applicationId = "com.fintracker.app"
        minSdk = 24
        targetSdk = 36
        versionCode = 2002
        versionName = "1.0.0"
    }

    flavorDimensions += "flavor-type"

    productFlavors {
        create("prod") {
            dimension = "flavor-type"
            applicationId = "com.fintracker.app"
            resValue("string", "app_name", "Fintracker")
        }
        create("beta") {
            dimension = "flavor-type"
            applicationIdSuffix = ".beta"
            resValue("string", "app_name", "Fintest")
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.3")
}

tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}
