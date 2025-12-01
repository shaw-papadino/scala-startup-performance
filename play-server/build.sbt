name := "play-server"
version := "1.0"
scalaVersion := "3.3.3"

lazy val root = (project in file("."))
  .enablePlugins(PlayScala)
  .settings(
    libraryDependencies ++= Seq(
      guice
    )
  )

Universal / javaOptions ++= Seq(
  "-Dpidfile.path=/dev/null",
  "-J-Xmx512m",
  "-J-Xms512m"
)

