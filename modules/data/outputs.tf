output "database" {
  value = var.enable_database ? {
    host       = aws_db_instance.this[0].address
    port       = aws_db_instance.this[0].port
    name       = aws_db_instance.this[0].db_name
    secret_arn = aws_db_instance.this[0].master_user_secret[0].secret_arn
  } : null
}

output "uploads_bucket" {
  value = {
    name = aws_s3_bucket.uploads.bucket
    arn  = aws_s3_bucket.uploads.arn
  }
}

output "jobs_queue" {
  value = {
    url     = aws_sqs_queue.jobs.url
    arn     = aws_sqs_queue.jobs.arn
    dlq_arn = aws_sqs_queue.jobs_dlq.arn
  }
}
