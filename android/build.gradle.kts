allprojects {
    repositories {
        google()
        mavenCentral()
        // [required] background_fetch
        maven(url = "${project(":background_fetch").projectDir}/libs")
        // flutter_wake_word local libs (required by the plugin)
        maven(url = uri("${project.projectDir}/libs"))
        maven(url = uri("${project(":flutter_wake_word").projectDir}/libs"))
        mavenLocal()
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
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
