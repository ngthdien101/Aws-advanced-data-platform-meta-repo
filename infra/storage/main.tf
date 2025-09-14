# Minimal storage scaffold (adjust to your org). Consider Lake Formation integration.

resource "aws_s3_bucket" "raw" {
  bucket = "dp-raw-${random_id.suffix.hex}"
}

resource "aws_s3_bucket" "curated" {
  bucket = "dp-curated-${random_id.suffix.hex}"
}

resource "random_id" "suffix" { byte_length = 2 }

output "raw_bucket" { value = aws_s3_bucket.raw.bucket }
output "curated_bucket" { value = aws_s3_bucket.curated.bucket }