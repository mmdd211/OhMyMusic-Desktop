plugins {
    kotlin("jvm") version "2.3.21"
    kotlin("plugin.compose") version "2.3.21"
    id("org.jetbrains.compose") version "1.10.3"
}

kotlin {
    jvmToolchain(17)
}

dependencies {
    implementation(compose.desktop.currentOs)
    implementation("org.json:json:20250517")
    implementation("io.github.dokar3:quickjs-kt-jvm:1.1.0")
}

tasks.register<Sync>("stageApp") {
    from(tasks.jar)
    from(configurations.runtimeClasspath)
    into(layout.buildDirectory.dir("probe-app"))
}

tasks.register<JavaExec>("runQuickJsProbe") {
    classpath = sourceSets.main.get().runtimeClasspath
    mainClass.set("probe.QuickJsProbeKt")
}

compose.desktop {
    application {
        mainClass = "probe.MainKt"
        nativeDistributions {
            packageName = "OhMyMusicComposeProbe"
            packageVersion = "0.1.0"
        }
    }
}
