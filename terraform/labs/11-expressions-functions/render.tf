# templatefile() renders a template with variables.
# We write the results to local files so you can open and check them (no EC2 needed).

resource "local_file" "user_data" {
  filename = "${path.module}/rendered/user-data.sh"
  content = templatefile("${path.module}/templates/userdata.sh.tftpl", {
    environment = var.environment
    packages    = ["nginx", "curl", "git"]
    web_ports   = local.web_ports
  })
}

resource "local_file" "index_html" {
  filename = "${path.module}/rendered/index.html"
  content = templatefile("${path.module}/templates/index.html.tftpl", {
    project = var.project
    env     = var.environment
    team    = local.team_emails
  })
}
