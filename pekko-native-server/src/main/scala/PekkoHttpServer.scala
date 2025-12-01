import org.apache.pekko.actor.ActorSystem
import org.apache.pekko.http.scaladsl.Http
import org.apache.pekko.http.scaladsl.server.Directives._
import org.apache.pekko.http.scaladsl.model.{ContentTypes, HttpEntity}

import scala.concurrent.ExecutionContextExecutor

object StartupTimer {
  val startTime: Long = System.currentTimeMillis()
  
  def getElapsedTime: Long = System.currentTimeMillis() - startTime
}

object PekkoHttpServer extends App {
  implicit val system: ActorSystem = ActorSystem("pekko-http-system")
  implicit val executionContext: ExecutionContextExecutor = system.dispatcher

  val route =
    path("health") {
      get {
        val json = s"""{"status":"ok","framework":"Pekko HTTP Native","startupTimeMs":${StartupTimer.getElapsedTime}}"""
        complete(HttpEntity(ContentTypes.`application/json`, json))
      }
    }

  val bindingFuture = Http().newServerAt("0.0.0.0", 8080).bind(route)

  println(s"Server online at http://0.0.0.0:8080/")
  println(s"Startup time: ${StartupTimer.getElapsedTime}ms")
  
  sys.addShutdownHook {
    bindingFuture
      .flatMap(_.unbind())
      .onComplete(_ => system.terminate())
  }
}

