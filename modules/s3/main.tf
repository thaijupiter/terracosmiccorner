resource "aws_s3_bucket" "bucket1" {
  bucket = var.bucket_name
}

resource "aws_s3_bucket_public_access_block" "bucket1_pub_acc_block" {
  bucket = aws_s3_bucket.bucket1.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_cloudfront_origin_access_control" "oac" {
  name                              = "cosmic-corner-oac"
  description                       = "Cosmic Corner Policy"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_s3_bucket_policy" "allow_cloudfront" {
  bucket = aws_s3_bucket.bucket1.id
  depends_on = [ aws_s3_bucket_public_access_block.bucket1_pub_acc_block ]
  policy = jsonencode({
    
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowCF",
      "Effect": "Allow",
      "Principal": {
        "Service": "cloudfront.amazonaws.com"
      },
      "Action": [
        "s3:GetObject"
      ],
      "Resource": "${aws_s3_bucket.bucket1.arn}/*",
      "Condition": {
        "StringEquals": {
          "AWS:SourceArn": aws_cloudfront_distribution.s3_distribution.arn
      }
    }
    }
  ]
})
}

resource "aws_s3_object" "object" {
  for_each = fileset("${path.root}/site", "**/*")
  bucket = aws_s3_bucket.bucket1.id
  key    = each.value
  source = "${path.root}/site/${each.value}"

  # The filemd5() function is available in Terraform 0.11.12 and later
  # For Terraform 0.11.11 and earlier, use the md5() function and the file() function:
  # etag = "${md5(file("path/to/file"))}"
  etag = filemd5("${path.root}/site/${each.value}")
  content_type = lookup({
    "html" = "text/html",
    "css"  = "text/css",
    "js"   = "application/javascript",
    "png"  = "image/png",
    "jpg"  = "image/jpeg",
    "jpeg" = "image/jpeg",
    "gif"  = "image/gif",
    "mp3"  = "audio/mpeg",
  }, split(".", each.value)[length(split(".", each.value)) - 1], "application/octet-stream")
  }

resource "aws_cloudfront_distribution" "s3_distribution" {
  origin {
    domain_name              = aws_s3_bucket.bucket1.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.oac.id
    origin_id                = local.origin_id
  }

  enabled             = true
  is_ipv6_enabled     = true
  comment             = "Cosmic Corner CF"
  default_root_object = "index.html"

  default_cache_behavior {
    allowed_methods  = ["GET", "HEAD"]
    cached_methods   = ["GET", "HEAD"]
    target_origin_id = local.origin_id

    forwarded_values {
      query_string = false

      cookies {
        forward = "none"
      }
    }
  viewer_protocol_policy = "redirect-to-https"
    min_ttl                = 0
    default_ttl            = 3600
    max_ttl                = 86400
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }
  
   price_class = "PriceClass_100"

viewer_certificate {
    cloudfront_default_certificate = true
  }
}