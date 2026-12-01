# Munaxa's own map (owner decision, 1 Dec 2026): one map file built from OpenStreetMap, in the
# PMTiles format, with its styles, fonts and icons, in a private bucket behind CloudFront. Every
# Munaxa app reads it with MapLibre (School's Live buses page and phone apps now; Work's geofenced
# check-in later). No map server runs and no outside map service is called, so a parent's or an
# employee's position is never sent to a third party just to draw the map.
#
# | Resource                         | What                                                          |
# | -------------------------------- | ------------------------------------------------------------- |
# | munaxa-shared-maps-<account>     | Private bucket: Block Public Access, SSE-S3, TLS only; read   |
# |                                  | only by this one distribution (origin access control)         |
# | CloudFront distribution          | HTTPS only, TLS 1.2+, GET/HEAD (+ OPTIONS for CORS), no logs  |
# | Certificate (us-east-1)          | maps_host, DNS validated in Cloudflare (owner step)           |
# | munaxa-platform-maps-publisher   | GitHub OIDC: only munaxa-platform's maps-refresh.yml on main, |
# |                                  | environment maps-publish; writes this bucket only             |
#
# It lives in bootstrap, not in stack/, because it is shared by every environment and has no
# hourly cost, and so that no deployer needs CloudFront permissions: the deployers' allow-list is
# unchanged and they cannot touch it (their writes are by name munaxa-<env>-*).
#
# Two steps, both in one owner CloudShell session (supporting script in the report):
#   1. -var maps_enabled=true: bucket, publisher, certificate (pending), distribution on its
#      *.cloudfront.net name. The owner adds two Cloudflare records (certificate validation, and
#      maps_host as a CNAME to the distribution, DNS only).
#   2. Once the certificate is ISSUED, -var maps_host_enabled=true: the distribution answers on
#      maps_host with that certificate.
# Then a follow-up PR makes both defaults true, as for testing_session_cleanup.
#
# Bucket layout (written by .github/workflows/maps-refresh.yml):
#
# | Key                                      | Cache-Control                 |
# | ---------------------------------------- | ----------------------------- |
# | tiles/munaxa-<YYYYMMDD>.pmtiles          | 1 year, immutable (new name   |
# |                                          | each refresh)                 |
# | assets/<basemaps-assets commit>/fonts/…  | 1 year, immutable             |
# | assets/<basemaps-assets commit>/sprites/…| 1 year, immutable             |
# | styles/<light|dark>-<en|ar>.json         | 5 minutes (points at the      |
# |                                          | current tiles file)           |

locals {
  maps_bucket = "${local.prefix}-maps-${var.account_id}"

  # AWS managed CloudFront policies (fixed ids, AWS documentation "Use managed cache policies" and
  # "Use managed origin request policies").
  cloudfront_caching_optimized = "658327ea-f89d-4fab-a63d-7e88639e58f6"
  cloudfront_cors_s3_origin    = "88a5eaf4-2fd4-4709-b370-b4c650ea3fcf"
}

resource "aws_s3_bucket" "maps" {
  count = var.maps_enabled ? 1 : 0

  bucket = local.maps_bucket
}

resource "aws_s3_bucket_public_access_block" "maps" {
  count = var.maps_enabled ? 1 : 0

  bucket                  = aws_s3_bucket.maps[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "maps" {
  count = var.maps_enabled ? 1 : 0

  bucket = aws_s3_bucket.maps[0].id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "maps" {
  count = var.maps_enabled ? 1 : 0

  bucket = aws_s3_bucket.maps[0].id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256" # CloudFront's origin access control reads SSE-S3 without a key grant
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "maps" {
  count = var.maps_enabled ? 1 : 0

  bucket = aws_s3_bucket.maps[0].id
  rule {
    id     = "incomplete-uploads"
    status = "Enabled"
    filter {}
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}

# CORS preflights (OPTIONS) reach the bucket through the CORS-S3Origin origin request policy; the
# answers to GET and HEAD carry the response headers policy's CORS headers.
resource "aws_s3_bucket_cors_configuration" "maps" {
  count = var.maps_enabled ? 1 : 0

  bucket = aws_s3_bucket.maps[0].id
  cors_rule {
    allowed_origins = var.maps_allowed_origins
    allowed_methods = ["GET", "HEAD"]
    allowed_headers = ["range", "if-match"]
    expose_headers  = ["ETag", "Content-Range", "Content-Length"]
    max_age_seconds = 3000
  }
}

resource "aws_s3_bucket_policy" "maps" {
  count = var.maps_enabled ? 1 : 0

  bucket = aws_s3_bucket.maps[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "TlsOnly"
        Effect    = "Deny"
        Principal = "*"
        Action    = "s3:*"
        Resource  = [aws_s3_bucket.maps[0].arn, "${aws_s3_bucket.maps[0].arn}/*"]
        Condition = { Bool = { "aws:SecureTransport" = "false" } }
      },
      {
        Sid       = "ThisDistributionReads"
        Effect    = "Allow"
        Principal = { Service = "cloudfront.amazonaws.com" }
        Action    = "s3:GetObject"
        Resource  = "${aws_s3_bucket.maps[0].arn}/*"
        Condition = { StringEquals = { "AWS:SourceArn" = aws_cloudfront_distribution.maps[0].arn } }
      },
    ]
  })

  depends_on = [aws_s3_bucket_public_access_block.maps]
}

# CloudFront takes certificates from us-east-1 only.
resource "aws_acm_certificate" "maps" {
  count    = var.maps_enabled ? 1 : 0
  provider = aws.us_east_1

  domain_name       = var.maps_host
  validation_method = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_cloudfront_origin_access_control" "maps" {
  count = var.maps_enabled ? 1 : 0

  name                              = "${local.prefix}-maps"
  description                       = "Munaxa maps bucket, read by its distribution only"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_response_headers_policy" "maps" {
  count = var.maps_enabled ? 1 : 0

  name    = "${local.prefix}-maps"
  comment = "Munaxa maps: CORS for Munaxa app origins only; security headers"

  cors_config {
    access_control_allow_credentials = false
    access_control_max_age_sec       = 3000
    origin_override                  = true

    access_control_allow_origins {
      items = var.maps_allowed_origins
    }
    access_control_allow_methods {
      items = ["GET", "HEAD", "OPTIONS"]
    }
    access_control_allow_headers {
      items = ["range", "if-match"]
    }
    access_control_expose_headers {
      items = ["ETag", "Content-Range", "Content-Length"]
    }
  }

  security_headers_config {
    content_type_options {
      override = true
    }
    strict_transport_security {
      access_control_max_age_sec = 31536000
      include_subdomains         = false
      override                   = true
    }
    referrer_policy {
      referrer_policy = "no-referrer"
      override        = true
    }
  }
}

resource "aws_cloudfront_distribution" "maps" {
  count = var.maps_enabled ? 1 : 0

  enabled         = true
  comment         = "Munaxa maps (${var.maps_host})"
  is_ipv6_enabled = true
  http_version    = "http2and3"
  # Europe, North America and the Middle East edges (Jordan first); not the most expensive regions.
  price_class = "PriceClass_200"
  aliases     = var.maps_host_enabled ? [var.maps_host] : []

  origin {
    origin_id                = "maps"
    domain_name              = aws_s3_bucket.maps[0].bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.maps[0].id
  }

  default_cache_behavior {
    target_origin_id           = "maps"
    viewer_protocol_policy     = "https-only"
    allowed_methods            = ["GET", "HEAD", "OPTIONS"]
    cached_methods             = ["GET", "HEAD"]
    compress                   = true
    cache_policy_id            = local.cloudfront_caching_optimized
    origin_request_policy_id   = local.cloudfront_cors_s3_origin
    response_headers_policy_id = aws_cloudfront_response_headers_policy.maps[0].id
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = !var.maps_host_enabled
    acm_certificate_arn            = var.maps_host_enabled ? aws_acm_certificate.maps[0].arn : null
    ssl_support_method             = var.maps_host_enabled ? "sni-only" : null
    minimum_protocol_version       = var.maps_host_enabled ? "TLSv1.2_2021" : "TLSv1"
  }

  # No access logs: a map request names the area someone looked at, and nothing needs it.
}

# --- Publisher: the monthly refresh ------------------------------------------------------------

data "aws_iam_policy_document" "maps_publisher_trust" {
  count = var.maps_enabled ? 1 : 0

  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc}:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc}:sub"
      values   = ["${local.subject["munaxa-platform"]}:environment:${var.maps_publish_environment}"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc}:ref"
      values   = ["refs/heads/main"]
    }
    condition {
      test     = "StringEquals"
      variable = "${local.oidc}:job_workflow_ref"
      values   = ["${var.github_owner}/munaxa-platform/.github/workflows/maps-refresh.yml@refs/heads/main"]
    }
  }
}

resource "aws_iam_role" "maps_publisher" {
  count = var.maps_enabled ? 1 : 0

  name                 = "munaxa-platform-maps-publisher"
  path                 = "/munaxa-shared/bootstrap/"
  description          = "Monthly map refresh: writes the Munaxa maps bucket only"
  assume_role_policy   = data.aws_iam_policy_document.maps_publisher_trust[0].json
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "maps_publisher" {
  count = var.maps_enabled ? 1 : 0

  name = "write-maps-bucket"
  role = aws_iam_role.maps_publisher[0].id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Sid = "List", Effect = "Allow", Action = "s3:ListBucket", Resource = aws_s3_bucket.maps[0].arn },
      {
        Sid      = "Write"
        Effect   = "Allow"
        Action   = "s3:PutObject"
        Resource = ["${aws_s3_bucket.maps[0].arn}/tiles/*", "${aws_s3_bucket.maps[0].arn}/assets/*", "${aws_s3_bucket.maps[0].arn}/styles/*"]
      },
      # Only old map files are ever removed; styles, fonts and icons are only replaced.
      { Sid = "RemoveOldTiles", Effect = "Allow", Action = "s3:DeleteObject", Resource = "${aws_s3_bucket.maps[0].arn}/tiles/*" },
    ]
  })
}

# --- Cost backstop -------------------------------------------------------------------------------

# CORS only limits browsers: anyone can download the map file directly. CloudFront's always-free
# tier (1 TB and 10 million requests a month) covers normal use many times over; this budget alerts
# early if something downloads far more (security review M1). The account budget stays the overall
# backstop. A WAF rate limit costs more per month than the map itself; the owner can add one, or
# move the distribution to CloudFront's flat-rate free plan, if this ever fires.
resource "aws_budgets_budget" "maps" {
  count = var.maps_enabled ? 1 : 0

  name         = "${local.prefix}-maps-monthly"
  budget_type  = "COST"
  limit_amount = tostring(var.maps_budget_limit_usd)
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  cost_filter {
    name   = "Service"
    values = ["Amazon CloudFront"]
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 50
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = var.budget_alert_emails
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = var.budget_alert_emails
  }
}
