# Data Store Integration Lab (AWS + Terraform)

## Project Overview
This project provisions a production-ready, highly available, secure, and fully automated multi-tier data storage architecture on AWS using **Terraform**. 

Instead of configuring resources manually via the AWS Management Console, this project implements Infrastructure as Code (IaC) to deploy a dedicated network (VPC), secure storage buckets, high-availability relational databases, fast NoSQL tables, and an in-memory caching tier.

---

## Architectural Breakdown: What We Built & Why

An enterprise application requires different storage tools optimized for different operations. This lab integrates four distinct data tiers:

### 1. Amazon S3 (The Secure Object Store)
* **What it does:** Stores raw unstructured data (e.g., user uploads, media files, or application logs).
* **Why we use it:** It offers unmatched durability and scales infinitely.
* **Benefits & Configurations:** * **Server-Side Encryption:** Configured with AWS managed KMS keys (`aws:kms`) to protect data at rest.
    * **Public Access Block:** Hardened against data leaks by completely blocking public internet access.
    * **Lifecycle Rules:** Configured to automatically move data to lower-cost tiers (Standard-IA after 30 days, Glacier after 60 days) and permanently delete them after 90 days to minimize storage costs.

### 2. Amazon RDS MySQL (The Relational Core)
* **What it does:** Acts as the primary transactional ledger for critical structured business logic (e.g., financial ledger or user profile schemas).
* **Why we use it:** Ensures strong data consistency, integrity, and complex relational querying capabilities.
* **Benefits & Configurations:**
    * **Multi-AZ Deployment:** Syncs data dynamically across two distinct physical AWS data center facilities (Availability Zones). If Zone A suffers an outage, AWS instantly fails over to Zone B with zero data loss or application downtime.
    * **Automated Backups:** Scheduled automated backup windows with a 7-day retention safety net.

### 3. Amazon DynamoDB (The Scalable NoSQL Layer)
* **What it does:** Stores rapid key-value application data (e.g., high-velocity user shopping carts or real-time event tracking streams).
* **Why we use it:** Designed for single-digit millisecond latency at any scale. It handles traffic spikes without needing server administration.
* **Benefits & Configurations:**
    * **Global Secondary Index (GSI):** Added an `OrderDateIndex` to avoid expensive database-wide lookups, allowing fast lookups by dates instead of just primary keys.
    * **On-Demand Capacity:** Uses `PAY_PER_REQUEST` pricing so it only incurs charges when actively processed.

### 4. Amazon ElastiCache Redis (The Speed Booster)
* **What it does:** Provides a high-speed, temporary in-memory database layer sitting in front of our main storage.
* **Why we use it:** Reading from server RAM (Redis) takes sub-milliseconds, whereas reading from disks (RDS/DynamoDB) takes milliseconds. 
* **Benefits & Configurations:**
    * **Reduced DB Load & Costs:** Caches popular requests so our permanent databases don't get choked by redundant lookups.
    * **High Availability:** Provisions a primary node and a replica node with automatic failover turned on.

---

## Network & Security Architecture
Databases should never be exposed directly to the public internet. This infrastructure is isolated using best practices:
* **Custom VPC:** Built a isolated network block (`10.0.0.0/16`) away from any default settings.
* **Isolated Subnets:** Resources are separated into individual availability zones (`us-east-1a` and `us-east-1b`).
* **Security Group Firewalls:** Virtual firewalls strictly lock out foreign networks, allowing entries *only* from traffic inside our own VPC on standard database ports (**3306** for MySQL, **6379** for Redis).

---

## Deployment Steps

### Prerequisites
* Terraform CLI installed.
* AWS CLI configured with active IAM admin permissions (`aws configure`).

### Execution Commands
1. **Initialize Workspace:** Downloads relevant cloud provider plug-ins.
   ```bash
   terraform init

   ### 1. Amazon S3 (The Secure Object Store)
* **What it does:** Stores raw unstructured data...
* **Benefits & Configurations:** Encryption, Public Access Block, Lifecycle Rules.

![Amazon S3 Console Verification](images/s3-bucket.png)

---

### 2. Amazon RDS MySQL (The Relational Core)
* **What it does:** Acts as the primary transactional ledger...

![Amazon RDS Multi-AZ Database Instance](images/rds-dashboard.png)

---

### 3. Amazon DynamoDB (The Scalable NoSQL Layer)
* **What it does:** Stores rapid key-value application data...

![Amazon DynamoDB Table and GSI Verification](images/dynamodb-table.png)


### 4. Here is how the application interacts with  backend resources 
![production-ready data architecture](images/Architecture.png)
