resource "docker_image" "wud" {
  name = "getwud/wud:9.13.0"
}

resource "docker_volume" "wud_store" {
  name = "wud_store"
}

resource "docker_container" "wud" {
  name    = "wud"
  image   = docker_image.wud.image_id
  restart = "always"

  env = [
    "TZ=Europe/London",
    "WUD_AUTH_ADMIN_USER=admin",
    "WUD_AUTH_ADMIN_PASSWORD__FILE=/run/secrets/wud_admin_password",
    "WUD_WATCHER_LOCAL_SOCKET=/run/user/1000/podman/podman.sock",
    "WUD_WATCHER_LOCAL_INCLUDE=^(graphana-main|influxdb|prometheus|telegraf|loki|alloy|rsyslog|radarr|jellyfin)$",
    "WUD_WATCHER_LOCAL_WATCHBYDEFAULT=false",
    "WUD_WATCHER_LOCAL_WATCHALL=false",
    "WUD_WATCHER_LOCAL_WATCHATSTART=true",
    "WUD_WATCHER_LOCAL_WATCHDIGESTDEFAULT=true",
    "WUD_WATCHER_LOCAL_WATCHEVENTS=false",
    "WUD_WATCHER_LOCAL_CRON=0 3 * * *",
    "WUD_TRIGGER_DOCKER_LOCAL_AUTO=true",
    "WUD_TRIGGER_DOCKER_LOCAL_ROLLBACK=true",
    "WUD_TRIGGER_DOCKER_LOCAL_ROLLBACKGRACE=10000",
    "WUD_TRIGGER_DOCKER_LOCAL_SELFUPDATE=false",
  ]

  ports {
    internal = 3000
    external = 3001
    ip       = "127.0.0.1"
  }

  volumes {
    volume_name    = docker_volume.wud_store.name
    container_path = "/store"
  }

  volumes {
    host_path      = abspath("${path.root}/wud/admin_password.txt")
    container_path = "/run/secrets/wud_admin_password"
    read_only      = true
  }

  volumes {
    host_path      = "/run/user/1000/podman/podman.sock"
    container_path = "/run/user/1000/podman/podman.sock"
  }
}
