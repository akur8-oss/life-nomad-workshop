job "batch-job" {
  datacenters = ["dc1"]
  type        = "batch"

  group "batch-job" {
    count = 8

    constraint {
      attribute = "${node.class}"
      value     = "batch"
    }

    task "worker" {
      driver = "docker"

      config {
        image   = "alpine"
        command = "sh"
        args    = ["-c", "echo 'Starting CPU stress'; dd if=/dev/zero of=/dev/null bs=1M & for i in $(seq 5 5 120); do sleep 5; echo \"Running... $i seconds elapsed\"; done; echo 'Finished'"]
      }

      resources {
        cpu    = 100
        memory = 200
      }
    }
  }
}
