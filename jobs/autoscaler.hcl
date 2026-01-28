job "autoscaler" {
  datacenters = ["dc1"]
  type        = "service"

  group "autoscaler" {
    count = 1

    constraint {
      attribute = "${node.class}"
      value     = "infra"
    }

    task "autoscaler" {
      driver = "exec"

      config {
        command = "/usr/local/bin/nomad-autoscaler"
        args    = ["agent", "-config", "/local/config.hcl", "-policy-dir", "/local/policies", "-log-level", "debug"]
      }

      template {
        destination = "local/config.hcl"
        data        = <<CONFIG_EOF
nomad {
  address = "http://{{ env "attr.unique.network.ip-address" }}:4646"
}

apm "nomad-apm" {
  driver = "nomad-apm"
}

target "aws-asg" {
  driver = "aws-asg"
  config = {
    aws_region = "CHANGE_THIS_TO_YOUR_REGION"
  }
}

strategy "target-value" {
  driver = "target-value"
}

policy_eval {
  workers = {
    cluster    = 1
    horizontal = 1
  }
}
CONFIG_EOF
      }

      template {
        destination = "local/policies/asg-scaling.hcl"
        data        = <<POLICY_EOF
scaling "cluster" {
  enabled = true
  min     = 0
  max     = 5

  policy {
    cooldown            = "10s"
    evaluation_interval = "10s"

    check "hasroom" {
      source = "nomad-apm"
      query  = "percentage-allocated_memory"

      strategy "target-value" {
        target = 70
      }
    }

    target "aws-asg" {
      aws_asg_name            = "nomad-CHANGE_THIS_TO_THE_NAME-clients"
      node_class              = "batch"
      node_drain_deadline     = "5m"
      node_selector_strategy  = "empty_ignore_system"
    }
  }
}
POLICY_EOF
      }

      resources {
        cpu    = 100
        memory = 128
      }
    }
  }
}
