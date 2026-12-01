plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
}

android {
    namespace = "com.fannz.zunifyg"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.fannz.zunifyg"
        minSdk = 24
        targetSdk = 35
        versionCode = 2
        versionName = "1.0.0"

        resourceConfigurations += listOf("en", "id", "in")
    }

    signingConfigs {
        create("release") {
            storeFile = file("zunify-release.p12")
            storePassword = System.getenv("ZUNIFY_STORE_PASSWORD")?.takeIf { it.isNotBlank() } ?: "zunifyfannz"
            keyAlias = System.getenv("ZUNIFY_KEY_ALIAS")?.takeIf { it.isNotBlank() } ?: "zunify_fannz"
            keyPassword = System.getenv("ZUNIFY_KEY_PASSWORD")?.takeIf { it.isNotBlank() } ?: "zunifyfannz"
            storeType = "PKCS12"
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
        debug {
            applicationIdSuffix = ".debug"
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = "17"
    }

    packaging {
        resources {
            excludes += listOf(
                "META-INF/*.kotlin_module",
                "META-INF/*.version",
                "META-INF/LICENSE*",
                "META-INF/NOTICE*",
                "META-INF/DEPENDENCIES",
                "DebugProbesKt.bin",
                "kotlin-tooling-metadata.json",
                "kotlin/**"
            )
        }
    }
}

dependencies {
    implementation("androidx.core:core-ktx:1.13.1")
    implementation("androidx.appcompat:appcompat:1.7.0")
    implementation("androidx.recyclerview:recyclerview:1.3.2")
    implementation("com.google.android.material:material:1.12.0")

    // Pure Media3 ExoPlayer + HLS Fallback + MediaSessionService (Zero Flutter/Skia bloat!)
    implementation("androidx.media3:media3-exoplayer:1.4.1")
    implementation("androidx.media3:media3-exoplayer-hls:1.4.1")
    implementation("androidx.media3:media3-session:1.4.1")

    // Lightweight Coroutines (Zero OkHttp, Zero Gson, Zero Glide/Coil!)
    implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.8.1")
}
