import java.util.Base64

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    id("kotlin-android")
    id("dev.flutter.flutter-gradle-plugin")
}

// REAL Android application only.
val veloraDartDefines = (project.findProperty("dart-defines") as String?)
    ?.split(",")?.filter { it.isNotBlank() }?.map {
        String(Base64.getDecoder().decode(it), Charsets.UTF_8)
    }.orEmpty()
val stagingTask = gradle.startParameter.taskNames.any { it.contains("staging", ignoreCase = true) }
val cloudProjectDefines = veloraDartDefines.filter { it.substringBefore("=") == "VELORA_FIREBASE_PROJECT" }
val conflictingCloudKeys = setOf("VELORA_STAGING", "USE_FIREBASE_EMULATORS", "FIREBASE_EMULATOR_HOST", "STAFF_DEMO", "AI1_MOCK_RECIPES", "RECIPE_CONNECTIVITY_DEMO", "AI1_LIVE_RECIPES")
val conflictingCloudProfile = stagingTask || veloraDartDefines.any { it.substringBefore("=") in conflictingCloudKeys }
if (cloudProjectDefines.isNotEmpty() &&
    (cloudProjectDefines != listOf("VELORA_FIREBASE_PROJECT=velora-73222") || conflictingCloudProfile)) {
    throw GradleException("Explicit Android cloud profile is invalid or conflicts with another profile.")
}
if (conflictingCloudProfile) {
    throw GradleException("Retired Android profile is not supported.")
}
val realCloudSelected = true
if (realCloudSelected) {
    val cloudJson = file("google-services.json")
    if (!cloudJson.isFile) {
        throw GradleException("REAL Android Firebase requires the approved google-services.json.")
    }
    val cloudConfig = groovy.json.JsonSlurper().parse(cloudJson) as? Map<*, *>
    val cloudInfo = cloudConfig?.get("project_info") as? Map<*, *>
    val cloudClient = (cloudConfig?.get("client") as? List<*>)?.singleOrNull() as? Map<*, *>
    val cloudClientInfo = cloudClient?.get("client_info") as? Map<*, *>
    val cloudAndroid = cloudClientInfo?.get("android_client_info") as? Map<*, *>
    if (cloudInfo?.get("project_id") != "velora-73222" ||
        cloudInfo?.get("project_number") != "384873169563" ||
        cloudClientInfo?.get("mobilesdk_app_id") != "1:384873169563:android:d83c95f3e2134983b63c3e" ||
        cloudAndroid?.get("package_name") != "com.example.velora") {
        throw GradleException("Android Google Services identity does not match the approved project/app/package.")
    }
}

android {
    namespace = "com.example.velora"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        isCoreLibraryDesugaringEnabled = true
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        applicationId = "com.example.velora"
        testInstrumentationRunner = "com.example.velora.AndroidSqliteJournalInstrumentation"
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

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

flutter {
    source = "../.."
}

androidComponents {
    onVariants(selector().all()) { variant ->
        if (realCloudSelected && variant.applicationId.get() != "com.example.velora") {
            throw GradleException("REAL Android Firebase requires package com.example.velora.")
        }
    }
}
