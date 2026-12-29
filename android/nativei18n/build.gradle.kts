// The Android side of @turystack/native-i18n. It is built as a project of the build that uses it (native-ui's
// android/settings.gradle.kts includes it), so it takes that build's version catalog and plugins.
plugins {
    alias(libs.plugins.android.library)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
}

android {
    namespace = "com.turystack.nativei18n"
    compileSdk = libs.versions.compileSdk.get().toInt()
    buildToolsVersion = libs.versions.buildTools.get()

    defaultConfig {
        minSdk = libs.versions.minSdk.get().toInt()
        testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        compose = true
    }

    testOptions {
        unitTests.isReturnDefaultValues = true
        targetSdk = libs.versions.targetSdk.get().toInt()
    }
}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    // Only for @Immutable: the labels are read inside compositions, and stable values skip recomposition.
    api(platform(libs.compose.bom))
    api(libs.compose.runtime)

    testImplementation(libs.junit)
    // CLDR plural rules for the JVM tests: android.icu is a stub off a device; ICU4J is the same code and data.
    testImplementation("com.ibm.icu:icu4j:76.1")

    androidTestImplementation(libs.androidx.test.junit)
    androidTestImplementation(libs.androidx.test.runner)
}
