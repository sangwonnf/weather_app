allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

val newBuildDir: Directory = rootProject.layout.buildDirectory.dir("../../build").get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")
}

// Isar 3.1 (and other pre-AGP 8 plugins) omit `namespace`, which AGP 8.7 requires
// when creating LibraryVariantBuilderImpl. Set it when the Android library plugin
// is applied — afterEvaluate is too late for this AGP version.
//
// Official isar_flutter_libs 3.1 ships 4KB-aligned libisar.so. Replace those
// JNI libs with 16KB-aligned binaries from isar_community_flutter_libs 3.3.2.
subprojects {
    val projectName = name
    pluginManager.withPlugin("com.android.library") {
        extensions.configure<com.android.build.api.dsl.LibraryExtension>("android") {
            if (namespace.isNullOrBlank()) {
                val fromManifest =
                    file("src/main/AndroidManifest.xml")
                        .takeIf { it.exists() }
                        ?.readText()
                        ?.let { Regex("""package="([^"]+)"""").find(it)?.groupValues?.get(1) }
                namespace = fromManifest
                    ?: group.toString().takeIf { it.isNotBlank() }
                    ?: "dev.flutter.${projectName.replace("-", "_")}"
            }
            if (projectName == "isar_flutter_libs") {
                sourceSets.named("main") {
                    jniLibs.setSrcDirs(
                        listOf(rootProject.file("../third_party/libisar_16kb")),
                    )
                }
            }
        }
        // isar_flutter_libs 3.1 hardcodes compileSdkVersion 30, so release resource
        // verification fails on androidx attrs (android:attr/lStar). Align with :app
        // in finalizeDsl, which runs after the plugin's own `android {}` block.
        if (projectName == "isar_flutter_libs") {
            extensions.configure<com.android.build.api.variant.LibraryAndroidComponentsExtension> {
                finalizeDsl { android ->
                    android.compileSdk = rootProject.project(":app")
                        .extensions.getByType<com.android.build.api.dsl.ApplicationExtension>()
                        .compileSdk
                }
            }
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
