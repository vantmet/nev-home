terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "4.5.0"
    }
  }
}

provider "docker" {
  #host = "unix:///run/podman/podman.sock"
}

resource "docker_network" "tig" {
  name   = "tig"
  ipv6   = true
  driver = "bridge"
  ipam_options = {
    driver = "host-local"
  }
}

# Pulls the image
resource "docker_image" "grafana" {
  name = "grafana/grafana:latest"
}

# Preserve Grafana instance state across container replacements.
resource "docker_volume" "grafana_config" {
  name   = "grafana_config"
  driver = "local"
  # Grafana runs as UID/GID 472; rootless Podman volumes default to 0:0.
  driver_opts = {
    GID = "472"
    UID = "472"
    o   = "uid=472,gid=472"
  }
}

# Create a container
resource "docker_container" "grafana" {
  image = docker_image.grafana.image_id
  name  = "grafana"
  networks_advanced {
    name = docker_network.tig.name
  }
  ports {
    internal = 3000
    external = 3000
  }
  volumes {
    volume_name    = docker_volume.grafana_config.name
    container_path = "/var/lib/grafana"
  }
  volumes {
    host_path      = abspath("${path.root}/grafana/provisioning")
    container_path = "/etc/grafana/provisioning"
    read_only      = true
  }
  volumes {
    host_path      = abspath("${path.root}/grafana/admin_password.txt")
    container_path = "/run/secrets/grafana_admin_password"
    read_only      = true
  }
  restart = "always"
  env = [
    "GF_SECURITY_ADMIN_USER=admin",
    "GF_SECURITY_ADMIN_PASSWORD__FILE=/run/secrets/grafana_admin_password",
  ]
}

moved {
  from = docker_image.graphana
  to   = docker_image.grafana
}

moved {
  from = docker_container.grapaha-main
  to   = docker_container.grafana
}
