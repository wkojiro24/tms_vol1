import { application } from "./application"
import HelloController from "./hello_controller"

application.register("hello", HelloController)
import LoadController from "./load_controller"
application.register("load", LoadController)
