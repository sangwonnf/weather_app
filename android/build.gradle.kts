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

// Pre-AGP 8 plugins omit `namespace`, which AGP 8.7 requires when creating
// LibraryVariantBuilderImpl. Set it when the Android library plugin is applied —
// afterEvaluate is too late for this AGP version.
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
        }
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
