package controllers

import javax.inject._
import play.api.mvc._
import play.api.libs.json.Json

object StartupTimer {
  val startTime: Long = System.currentTimeMillis()
  
  def getElapsedTime: Long = System.currentTimeMillis() - startTime
}

@Singleton
class HealthController @Inject()(val controllerComponents: ControllerComponents) 
  extends BaseController {
  
  def health() = Action {
    Ok(Json.obj(
      "status" -> "ok",
      "framework" -> "Play Framework",
      "startupTimeMs" -> StartupTimer.getElapsedTime
    ))
  }
}

