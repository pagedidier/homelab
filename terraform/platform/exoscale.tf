locals {
  sos_zone = "ch-gva-2"
}

# Long term storage for Thanos (k8s/k3s_prod/monitoring)
resource "aws_s3_bucket" "thanos" {
  bucket = "twop-thanos-k3s-prod"

  lifecycle {
    prevent_destroy = true
  }
}

resource "exoscale_iam_role" "thanos" {
  name        = "thanos-k3s-prod"
  description = "Read-write access to the Thanos bucket"
  editable    = true

  policy = {
    default_service_strategy = "deny"
    services = {
      sos = {
        type = "rules"
        rules = [
          {
            expression = "operation in ['list-sos-buckets-usage', 'list-buckets']"
            action     = "allow"
          },
          {
            expression = "parameters.bucket != '${aws_s3_bucket.thanos.bucket}'"
            action     = "deny"
          },
          {
            expression = "operation in ['create-bucket', 'delete-bucket']"
            action     = "deny"
          },
          {
            expression = "true"
            action     = "allow"
          },
        ]
      }
    }
  }
}

resource "exoscale_iam_api_key" "thanos" {
  name    = "thanos-k3s-prod"
  role_id = exoscale_iam_role.thanos.id
}
