job "batch-job" {
  datacenters = ["dc1"]
  type        = "batch"

  group "batch-job" {
    count = 10

    constraint {
      attribute = "${node.class}"
      value     = "batch"
    }

    task "worker" {
      driver = "docker"

      config {
        image   = "alpine"
        command = "sh"
        args    = ["-c", "echo 'Starting CPU stress'; dd if=/dev/zero of=/dev/null bs=1M & sleep 120"]
      }

      resources {
        cpu    = 500
        memory = 64
      }
    }
  }
}
