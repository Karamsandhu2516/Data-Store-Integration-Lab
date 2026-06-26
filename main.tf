# ==========================================
# 1. NEW CUSTOM NETWORKING & FIREWALLS
# ==========================================

# Create a fresh, dedicated network for this project
resource "aws_vpc" "lab_vpc" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "${var.environment}-lab-vpc"
  }
}

# Create Subnet A in Zone A
resource "aws_subnet" "lab_subnet_a" {
  vpc_id            = aws_vpc.lab_vpc.id
  cidr_block        = "10.0.1.0/24"
  availability_zone = "${var.aws_region}a"

  tags = {
    Name = "${var.environment}-subnet-a"
  }
}

# Create Subnet B in Zone B (Required for Multi-AZ)
resource "aws_subnet" "lab_subnet_b" {
  vpc_id            = aws_vpc.lab_vpc.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "${var.aws_region}b"

  tags = {
    Name = "${var.environment}-subnet-b"
  }
}

# Subnet Group telling RDS where to launch its primary and standby servers
resource "aws_db_subnet_group" "rds_sg" {
  name       = "${var.environment}-rds-subnet-group"
  subnet_ids = [aws_subnet.lab_subnet_a.id, aws_subnet.lab_subnet_b.id]
}

# Subnet Group telling Redis where to distribute its caching nodes
resource "aws_elasticache_subnet_group" "redis_sg" {
  name       = "${var.environment}-redis-subnet-group"
  subnet_ids = [aws_subnet.lab_subnet_a.id, aws_subnet.lab_subnet_b.id]
}

# Firewall for RDS: Blocks public internet, allows port 3306 inside our VPC
resource "aws_security_group" "rds_access" {
  name   = "${var.environment}-rds-sg"
  vpc_id = aws_vpc.lab_vpc.id

  ingress {
    from_port   = 3306
    to_port     = 3306
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.lab_vpc.cidr_block]
  }
}

# Firewall for Redis: Blocks public internet, allows port 6379 inside our VPC
resource "aws_security_group" "redis_access" {
  name   = "${var.environment}-redis-sg"
  vpc_id = aws_vpc.lab_vpc.id

  ingress {
    from_port   = 6379
    to_port     = 6379
    protocol    = "tcp"
    cidr_blocks = [aws_vpc.lab_vpc.cidr_block]
  }
}


# ==========================================
# 2. ENCRYPTED S3 BUCKET + LIFECYCLE RULES
# ==========================================

resource "aws_s3_bucket" "data_store" {
  bucket        = "datastore-lab-bucket-${var.environment}-${random_id.bucket_suffix.hex}"
  force_destroy = true
}

# Generates a unique 4-byte random string for global bucket uniqueness
resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# Encryption rule: Uses AWS managed KMS keys to lock down bucket files
resource "aws_s3_bucket_server_side_encryption_configuration" "s3_enc" {
  bucket = aws_s3_bucket.data_store.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "aws:kms"
    }
  }
}

# Blocks all public access to the bucket
resource "aws_s3_bucket_public_access_block" "s3_block" {
  bucket = aws_s3_bucket.data_store.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Automatically manages object storage lifecycle tiers to control costs
resource "aws_s3_bucket_lifecycle_configuration" "s3_lifecycle" {
  bucket = aws_s3_bucket.data_store.id

  rule {
    id     = "archive-and-cleanup"
    status = "Enabled"

    filter {} # Added to explicitly target the entire bucket and resolve the warning

    transition {
      days          = 30
      storage_class = "STANDARD_IA"
    }

    transition {
      days          = 60
      storage_class = "GLACIER"
    }

    expiration {
      days = 90
    }
  }
}


# ==========================================
# 3. MULTI-AZ RDS MYSQL DATABASE
# ==========================================

resource "aws_db_instance" "multi_az_db" {
  identifier           = "${var.environment}-mysql-db"
  allocated_storage    = 20
  engine               = "mysql"
  engine_version       = "8.0"
  instance_class       = var.rds_instance 
  db_name              = "labdb"
  username             = var.db_username  
  password             = var.db_password  
  db_subnet_group_name = aws_db_subnet_group.rds_sg.name
  vpc_security_group_ids = [aws_security_group.rds_access.id]
  skip_final_snapshot  = true

  # Multi-AZ sets up synchronous physical cloning across Zone A and Zone B
  multi_az                = true
  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  storage_encrypted       = true
}


# ==========================================
# 4. DYNAMODB TABLE WITH INDEX (GSI)
# ==========================================

resource "aws_dynamodb_table" "user_orders" {
  name         = "${var.environment}-user-orders"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "UserId"  
  range_key    = "OrderId" 

  attribute {
    name = "UserId"
    type = "S"
  }

  attribute {
    name = "OrderId"
    type = "S"
  }

  attribute {
    name = "OrderDate"
    type = "S"
  }

  # Global Secondary Index: Allows blazing-fast queries looking for OrderDate
  global_secondary_index {
    name            = "OrderDateIndex"
    hash_key        = "OrderDate"
    projection_type = "ALL"
  }

  point_in_time_recovery {
    enabled = true
  }

  server_side_encryption {
    enabled = true
  }
}


# ==========================================
# 5. ELASTICACHE REDIS CLUSTER
# ==========================================

resource "aws_elasticache_replication_group" "redis_cache" {
  replication_group_id       = "${var.environment}-redis-cluster"
  description                = "Redis cluster for caching tier"
  node_type                  = var.redis_instance 
  num_cache_clusters         = 2 
  automatic_failover_enabled = true
  engine                     = "redis"
  engine_version             = "7.0"
  port                       = 6379
  subnet_group_name          = aws_elasticache_subnet_group.redis_sg.name
  security_group_ids         = [aws_security_group.redis_access.id]
  at_rest_encryption_enabled = true
  transit_encryption_enabled = true
}


# ==========================================
# 6. OUTPUT VALUES 
# ==========================================

output "vpc_id" {
  value = aws_vpc.lab_vpc.id
}

output "s3_bucket_name" {
  value = aws_s3_bucket.data_store.id
}

output "rds_endpoint" {
  value = aws_db_instance.multi_az_db.endpoint
}

output "dynamodb_table_arn" {
  value = aws_dynamodb_table.user_orders.arn
}

output "redis_primary_endpoint" {
  value = aws_elasticache_replication_group.redis_cache.primary_endpoint_address
}