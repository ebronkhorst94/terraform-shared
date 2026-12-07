locals {
  observability_enabled = var.observability != null
  management_port       = local.observability_enabled ? coalesce(var.observability.management_port, var.container_port) : null

  collector_config = !local.observability_enabled ? null : yamlencode({
    extensions = {
      sigv4auth = {
        region  = local.region
        service = "aps"
      }
    }

    receivers = {
      prometheus = {
        config = {
          global = {
            scrape_interval = var.observability.scrape_interval
            scrape_timeout  = "10s"
          }
          scrape_configs = [{
            job_name     = var.name
            metrics_path = "/actuator/prometheus"
            scheme       = "http"
            static_configs = [{
              targets = ["127.0.0.1:${local.management_port}"]
              labels = {
                service     = var.name
                environment = var.environment
              }
            }]
          }]
        }
      }

      otlp = {
        protocols = {
          grpc = { endpoint = "127.0.0.1:4317" }
          http = { endpoint = "127.0.0.1:4318" }
        }
      }
    }

    processors = {
      memory_limiter = {
        check_interval  = "1s"
        limit_mib       = floor(var.observability.memory * 0.75)
        spike_limit_mib = floor(var.observability.memory * 0.2)
      }

      "resource_detection/ecs" = {
        detectors = ["ecs"]
        timeout   = "5s"
        override  = false
      }

      batch = {
        timeout         = "5s"
        send_batch_size = 1000
      }
    }

    exporters = {
      prometheus_remote_write = {
        endpoint = var.observability.amp_remote_write_url
        auth     = { authenticator = "sigv4auth" }

        # Promotes the ECS detector's task attributes to labels, giving each replica a distinct series
        resource_to_telemetry_conversion = { enabled = true }

        remote_write_queue = {
          enabled       = true
          num_consumers = 1
          queue_size    = 1000
        }
      }

      awsxray = {
        region = local.region
      }
    }

    service = {
      extensions = ["sigv4auth"]
      pipelines = {
        metrics = {
          receivers  = ["prometheus"]
          processors = ["memory_limiter", "resource_detection/ecs", "batch"]
          exporters  = ["prometheus_remote_write"]
        }
        traces = {
          receivers  = ["otlp"]
          processors = ["memory_limiter", "resource_detection/ecs", "batch"]
          exporters  = ["awsxray"]
        }
      }
    }
  })

  observability_environment = !local.observability_enabled ? {} : {
    OTEL_RESOURCE_ATTRIBUTES = "service.name=${var.name},deployment.environment=${var.environment}"
    OTEL_SAMPLE_RATIO        = tostring(var.observability.sample_ratio)
    OTEL_TRACES_ENDPOINT     = "http://127.0.0.1:4318/v1/traces"
  }

  observability_containers = !local.observability_enabled ? [] : [{
    name      = "adot-collector"
    image     = var.observability.collector_image
    essential = false
    cpu       = var.observability.cpu
    memory    = var.observability.memory

    environment = [{
      name  = "AOT_CONFIG_CONTENT"
      value = local.collector_config
    }]

    restartPolicy = {
      enabled              = true
      restartAttemptPeriod = 60
    }

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        awslogs-group         = aws_cloudwatch_log_group.main.name
        awslogs-region        = local.region
        awslogs-stream-prefix = "adot-collector"
      }
    }
  }]
}
