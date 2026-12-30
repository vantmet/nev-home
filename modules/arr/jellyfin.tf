terraform {
  required_providers {
    docker = {
      source  = "kreuzwerker/docker"
      version = "4.5.0"
    }
    radarr = {
      source  = "devopsarr/radarr"
      version = "2.6.0"
    }
  }
}

provider "docker" {
  #host = "unix:///run/podman/podman.sock"
}

locals {
  puid         = "1000"
  pgid         = "1000"
  tz           = "Europe/London"
  config_root  = "/opt/media-configs"
  storage_root = "/mnt/storage/data"
}

resource "docker_network" "media_net" {
  name = "media_network"
  ipam_options = {
    driver = "host-local"
  }
}

resource "docker_image" "jellyfin" {
  name         = "lscr.io/linuxserver/jellyfin:latest"
  keep_locally = true
}

resource "docker_container" "jellyfin" {
  name    = "jellyfin"
  image   = docker_image.jellyfin.image_id
  restart = "unless-stopped"

  networks_advanced {
    name = docker_network.media_net.name
  }

  env = [
    "PUID=${local.puid}",
    "PGID=${local.pgid}",
    "TZ=${local.tz}"
  ]

  ports {
    internal = 8096
    external = 8096
  }

  volumes {
    host_path      = "${local.config_root}/jellyfin"
    container_path = "/config"
  }

  volumes {
    host_path      = "${local.storage_root}/media"
    container_path = "/data/media"
  }

  # Passes GPU to container for hardware transcoding (remove if headless/no iGPU)
  devices {
    host_path      = "/dev/dri"
    container_path = "/dev/dri"
  }

  # Podman exposes /dev/dri but does not report it through the Docker API.
  lifecycle {
    ignore_changes = [devices]
  }
}
