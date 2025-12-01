error id: file://<WORKSPACE>/pekko-native-server/build.sbt:
file://<WORKSPACE>/pekko-native-server/build.sbt
empty definition using pc, found symbol in pc: 
empty definition using semanticdb
empty definition using fallback
non-local guesses:
	 -PathList.
	 -PathList#
	 -PathList().
	 -scala/Predef.PathList.
	 -scala/Predef.PathList#
	 -scala/Predef.PathList().
offset: 625
uri: file://<WORKSPACE>/pekko-native-server/build.sbt
text:
```scala
name := "pekko-native-server"
version := "1.0"
scalaVersion := "3.3.3"

val PekkoVersion = "1.1.2"
val PekkoHttpVersion = "1.1.0"

libraryDependencies ++= Seq(
  "org.apache.pekko" %% "pekko-actor-typed" % PekkoVersion,
  "org.apache.pekko" %% "pekko-stream" % PekkoVersion,
  "org.apache.pekko" %% "pekko-http" % PekkoHttpVersion,
  "org.slf4j" % "slf4j-simple" % "2.0.9"
)

enablePlugins(NativeImagePlugin)

Compile / mainClass := Some("PekkoHttpServer")

// sbt-assembly設定（トレースエージェント用）
assembly / assemblyMergeStrategy := {
  case PathList("META-INF", "versions", "9", "module-info.class") => MergeStrategy.discard
  case @@PathList("META-INF", xs @ _*) => MergeStrategy.discard
  case "reference.conf" => MergeStrategy.concat
  case _ => MergeStrategy.first
}
assembly / mainClass := Some("PekkoHttpServer")

// 使用するGraalVMバージョン指定
nativeImageVersion := "22.3.0"
nativeImageJvm := "graalvm-java17"

// Native Image 設定
// トレースエージェントで生成された設定ファイルを使用
nativeImageOptions ++= Seq(
  "--no-fallback",
  "--report-unsupported-elements-at-runtime",
  "--install-exit-handlers",
  "-H:+ReportExceptionStackTraces",
  // ビルド時に初期化するパッケージ
  "--initialize-at-build-time=scala",
  "--initialize-at-build-time=org.apache.pekko",
  "--initialize-at-build-time=com.typesafe.config",
  "--initialize-at-build-time=org.slf4j",
  "--initialize-at-build-time=org.parboiled2",
  "--initialize-at-build-time=org.reactivestreams",
  // 実行時に初期化（Randomを使用するクラス）
  "--initialize-at-run-time=scala.util.Random$",
  "--initialize-at-run-time=org.apache.pekko.routing.TailChoppingRoutees",
  "--initialize-at-run-time=org.apache.pekko.routing.RandomRoutees"
)

```


#### Short summary: 

empty definition using pc, found symbol in pc: 