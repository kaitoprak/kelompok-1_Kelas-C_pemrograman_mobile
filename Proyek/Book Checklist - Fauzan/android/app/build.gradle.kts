import java.util.Properties

plugins {
    id("com.android.application")
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// ---- Release signing -------------------------------------------------------
// Release builds are signed with the upload keystore, configured in ONE of:
//   1. android/key.properties (git-ignored; see README "Build release
//      Android"): storeFile, storePassword, keyAlias, keyPassword.
//   2. Environment variables (for CI / build machines; used only when
//      key.properties does not exist): MYSHELF_UPLOAD_STORE_FILE,
//      MYSHELF_UPLOAD_STORE_PASSWORD, MYSHELF_UPLOAD_KEY_ALIAS,
//      MYSHELF_UPLOAD_KEY_PASSWORD.
// Debug builds never need it. A release build without complete signing
// fails instead of silently falling back to the debug key. Only the names of
// missing settings are ever reported, never their values.
val keystorePropertiesFile = rootProject.file("key.properties")
val usesKeyProperties = keystorePropertiesFile.exists()
val signingSource =
    if (usesKeyProperties) {
        "android/key.properties"
    } else {
        "the MYSHELF_UPLOAD_* environment variables"
    }
val signingValues: Map<String, String?> =
    if (usesKeyProperties) {
        val properties = Properties().apply {
            keystorePropertiesFile.inputStream().use { load(it) }
        }
        listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
            .associateWith { properties.getProperty(it) }
    } else {
        mapOf(
            "storeFile" to System.getenv("MYSHELF_UPLOAD_STORE_FILE"),
            "storePassword" to System.getenv("MYSHELF_UPLOAD_STORE_PASSWORD"),
            "keyAlias" to System.getenv("MYSHELF_UPLOAD_KEY_ALIAS"),
            "keyPassword" to System.getenv("MYSHELF_UPLOAD_KEY_PASSWORD"),
        )
    }
val missingSigningProperties = signingValues.filterValues { it.isNullOrBlank() }.keys
// storeFile may be absolute or relative to the android/ directory.
val releaseStoreFile =
    signingValues["storeFile"]?.takeIf { it.isNotBlank() }?.let { rootProject.file(it) }
val releaseSigningProblem: String? = when {
    !usesKeyProperties && missingSigningProperties.size == 4 ->
        "neither android/key.properties nor the MYSHELF_UPLOAD_* environment " +
            "variables are set"
    missingSigningProperties.isNotEmpty() ->
        "$signingSource is incomplete (missing: ${missingSigningProperties.joinToString()})"
    releaseStoreFile?.isFile != true ->
        "the keystore set as storeFile in $signingSource does not exist"
    else -> null
}

// Verification only: `-Pmyshelf.allowUnsignedRelease=true` builds an
// UNSIGNED release (app-release-unsigned.apk) so R8/minification can be
// checked on machines without the upload key. Such an APK cannot be
// installed or uploaded to Google Play. It never enables the debug key.
val allowUnsignedRelease =
    (project.findProperty("myshelf.allowUnsignedRelease") as String?) == "true"

android {
    namespace = "com.myshelf.my_shelf"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications (java.time on older APIs).
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Must match the Android app registered in Firebase
        // (android/app/google-services.json, package_name). Changing it needs
        // a new Firebase Android app and google-services.json, and is
        // permanent once published on Google Play. See README "Identitas
        // aplikasi" before changing it.
        applicationId = "com.myshelf.my_shelf"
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

    signingConfigs {
        if (releaseSigningProblem == null) {
            create("release") {
                storeFile = releaseStoreFile
                storePassword = signingValues["storePassword"]
                keyAlias = signingValues["keyAlias"]
                keyPassword = signingValues["keyPassword"]
            }
        }
    }

    buildTypes {
        release {
            // Never the debug key: unsigned until signing is set up, and the
            // check below stops the build in that case.
            signingConfig =
                if (releaseSigningProblem == null) {
                    signingConfigs.getByName("release")
                } else {
                    null
                }
        }
    }
}

// Fail release builds early with a clear message when signing is missing.
// Debug and profile builds are not affected.
val releaseTaskPattern = Regex("^(assemble|bundle|package|install|sign)Release")
gradle.taskGraph.whenReady {
    val releaseRequested = allTasks.any { task ->
        task.project == project && releaseTaskPattern.containsMatchIn(task.name)
    }
    if (releaseRequested && releaseSigningProblem != null && !allowUnsignedRelease) {
        throw GradleException(
            "Release signing is not configured: $releaseSigningProblem. " +
                "Create an upload keystore and android/key.properties as " +
                "described in README.md (Build release Android), or set the " +
                "MYSHELF_UPLOAD_* environment variables.",
        )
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
