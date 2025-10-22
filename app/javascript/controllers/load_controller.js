import { Controller } from "@hotwired/stimulus"
export default class extends Controller {
  show(e){
    e.preventDefault()
    const frame = document.getElementById("new_daily_report")
    if(frame) frame.src = "/daily_reports/new"
  }
}
