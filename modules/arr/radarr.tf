variable "radarr_api_key" {
  type        = string
  description = "API key for Radarr"
  sensitive   = true
}

resource "docker_image" "radarr" {
  name         = "lscr.io/linuxserver/radarr:latest"
  keep_locally = true
}

resource "docker_container" "radarr" {
  name         = "radarr"
  image        = docker_image.radarr.image_id
  restart      = "unless-stopped"
  wait         = true
  wait_timeout = 180

  healthcheck {
    test         = ["CMD", "curl", "-f", "http://localhost:7878/ping"]
    interval     = "10s"
    timeout      = "5s"
    retries      = 18
    start_period = "30s"
  }

  labels {
    label = "com.nev-home.radarr-api-key-sha256"
    value = filesha256(abspath("${path.root}/radarr/api_key.txt"))
  }

  networks_advanced {
    name = docker_network.media_net.name
  }

  env = [
    "PUID=${local.puid}",
    "PGID=${local.pgid}",
    "TZ=${local.tz}",
    "FILE__Radarr__Auth__ApiKey=/run/secrets/radarr_api_key",
  ]

  ports {
    internal = 7878
    external = 7878
  }

  volumes {
    host_path      = "${local.config_root}/radarr"
    container_path = "/config"
  }

  volumes {
    host_path      = abspath("${path.root}/radarr/api_key.txt")
    container_path = "/run/secrets/radarr_api_key"
    read_only      = true
  }

  volumes {
    host_path      = local.storage_root
    container_path = "/data"
  }
}

data "radarr_media_management" "current" {
  depends_on = [docker_container.radarr]
}

resource "radarr_media_management" "settings" {
  auto_rename_folders                         = data.radarr_media_management.current.auto_rename_folders
  auto_unmonitor_previously_downloaded_movies = data.radarr_media_management.current.auto_unmonitor_previously_downloaded_movies
  chmod_folder                                = data.radarr_media_management.current.chmod_folder
  chown_group                                 = data.radarr_media_management.current.chown_group
  copy_using_hardlinks                        = true
  create_empty_movie_folders                  = data.radarr_media_management.current.create_empty_movie_folders
  delete_empty_folders                        = data.radarr_media_management.current.delete_empty_folders
  download_propers_and_repacks                = data.radarr_media_management.current.download_propers_and_repacks
  enable_media_info                           = data.radarr_media_management.current.enable_media_info
  extra_file_extensions                       = data.radarr_media_management.current.extra_file_extensions
  file_date                                   = data.radarr_media_management.current.file_date
  import_extra_files                          = data.radarr_media_management.current.import_extra_files
  minimum_free_space_when_importing           = data.radarr_media_management.current.minimum_free_space_when_importing
  paths_default_static                        = data.radarr_media_management.current.paths_default_static
  recycle_bin                                 = data.radarr_media_management.current.recycle_bin
  recycle_bin_cleanup_days                    = data.radarr_media_management.current.recycle_bin_cleanup_days
  rescan_after_refresh                        = data.radarr_media_management.current.rescan_after_refresh
  set_permissions_linux                       = data.radarr_media_management.current.set_permissions_linux
  skip_free_space_check_when_importing        = data.radarr_media_management.current.skip_free_space_check_when_importing
  use_script_import                           = data.radarr_media_management.current.use_script_import
  script_import_path                          = data.radarr_media_management.current.script_import_path

  depends_on = [docker_container.radarr]
}

data "radarr_quality_profiles" "existing" {
  depends_on = [docker_container.radarr]
}

locals {
  ultra_hd_profile = one([
    for profile in data.radarr_quality_profiles.existing.quality_profiles : profile
    if profile.name == "Ultra-HD"
  ])
}

resource "radarr_quality_profile" "ultra_hd" {
  name                     = local.ultra_hd_profile.name
  upgrade_allowed          = local.ultra_hd_profile.upgrade_allowed
  cutoff                   = local.ultra_hd_profile.cutoff
  cutoff_format_score      = local.ultra_hd_profile.cutoff_format_score
  format_items             = local.ultra_hd_profile.format_items
  language                 = local.ultra_hd_profile.language
  min_format_score         = local.ultra_hd_profile.min_format_score
  min_upgrade_format_score = local.ultra_hd_profile.min_upgrade_format_score
  quality_groups           = local.ultra_hd_profile.quality_groups

  depends_on = [docker_container.radarr]
}

resource "radarr_root_folder" "movies" {
  path       = "/data/media/movies"
  depends_on = [docker_container.radarr]
}

output "ultra_hd_profile_id" {
  value = tostring(local.ultra_hd_profile.id)
}
