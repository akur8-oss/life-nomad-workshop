job "redis-simple" {
  datacenters = ["dc1"]
  type        = "service"

  group "redis" {
    count = 1

    network {
      mode = "host"
      port "db" {
        static = 6379
      }
      port "insight" {
        static = 5540
      }
    }

    task "redis" {
      driver = "docker"

      config {
        image        = "redis:7"
        network_mode = "host"
      }

      resources {
        cpu    = 200
        memory = 256
      }
    }

    task "redisinsight" {
      driver = "docker"

      config {
        image        = "redis/redisinsight:latest"
        network_mode = "host"
      }

      env {
        RI_REDIS_HOST = "localhost"
        RI_REDIS_PORT = "6379"
      }

      resources {
        cpu    = 200
        memory = 256
      }
    }

    service {
      name     = "redis"
      port     = "db"
      provider = "nomad"
    }

    service {
      name     = "redisinsight"
      port     = "insight"
      provider = "nomad"
    }
  }
}
