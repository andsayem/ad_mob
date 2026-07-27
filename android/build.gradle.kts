allprojects {
    repositories {
        google()
        mavenCentral()
    }

    // Apply Kotlin Android plugin to all Android library subprojects
    // This must be done before subprojects are evaluated so that
    // third-party packages like jni can use the kotlin {} DSL
    if (project.plugins.hasPlugin("com.android.library") ||
        project.name == "jni") {
        project.plugins.apply("org.jetbrains.kotlin.android")
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
subprojects {
    project.evaluationDependsOn(":app")

    // Apply Kotlin Android plugin to subprojects that need it (like jni package)
    if (project.plugins.hasPlugin("com.android.library")) {
        project.plugins.apply("org.jetbrains.kotlin.android")
    }
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
