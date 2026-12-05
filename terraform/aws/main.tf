# =====================================================================
# PART 1: THE NETWORK
# Think of this as building the "land and roads" for our servers.
# =====================================================================

# Ask AWS which data centers (availability zones) exist in this region
data "aws_availability_zones" "available" {
  state = "available"
}

# The private network that holds everything
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = { Name = "${var.project_name}-network" }
}

# The front door to the internet
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = { Name = "${var.project_name}-internet-gateway" }
}

# PUBLIC area: the web server lives here and can reach the internet
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true

  tags = { Name = "${var.project_name}-public-subnet" }
}

# PRIVATE areas: the database lives here with no route to the internet.
# AWS requires two of them, in two different data centers.
resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.private_subnet_cidrs[count.index]
  availability_zone = data.aws_availability_zones.available.names[count.index]

  tags = { Name = "${var.project_name}-private-subnet-${count.index + 1}" }
}

# Road map for the public area: all outside traffic goes through the front door
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = { Name = "${var.project_name}-public-routes" }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}


# =====================================================================
# PART 2: SECURITY RULES
# Think of these as the "security guards" at each door.
# =====================================================================

# Guard for the web server
resource "aws_security_group" "web" {
  name        = "${var.project_name}-web-security"
  description = "Rules for the web server"
  vpc_id      = aws_vpc.main.id

  # SSH (port 22): ONLY your own IP address is allowed in
  ingress {
    description = "SSH from my IP only"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["${var.my_public_ip}/32"]
  }

  # HTTP (port 80): everyone on the internet can visit the website
  ingress {
    description = "Website traffic from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow the server to reach out to the internet (updates, downloads)
  egress {
    description = "Allow all outgoing traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.project_name}-web-security" }
}

# Guard for the database
resource "aws_security_group" "database" {
  name        = "${var.project_name}-database-security"
  description = "Rules for the MySQL database"
  vpc_id      = aws_vpc.main.id

  # MySQL (port 3306): ONLY the web server is allowed in.
  # There is no rule for the public internet, so it stays closed.
  ingress {
    description     = "MySQL from the web server only"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.web.id]
  }

  tags = { Name = "${var.project_name}-database-security" }
}


# =====================================================================
# PART 3: THE UBUNTU VIRTUAL MACHINE
# =====================================================================

# Find the newest official Ubuntu 22.04 image from Canonical (Ubuntu's maker)
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# Upload your public key so you can log in with SSH
resource "aws_key_pair" "main" {
  key_name   = "${var.project_name}-terraform-key"
  public_key = file(var.public_key_path)
}

# The server itself
resource "aws_instance" "web" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.web.id]
  key_name                    = aws_key_pair.main.key_name
  associate_public_ip_address = true

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
  }

  tags = { Name = "${var.project_name}-web-server" }
}


# =====================================================================
# PART 4: THE MANAGED MYSQL DATABASE (Amazon RDS)
# =====================================================================

# Tell the database which private areas it may live in
resource "aws_db_subnet_group" "main" {
  name       = "${var.project_name}-db-subnets"
  subnet_ids = aws_subnet.private[*].id

  tags = { Name = "${var.project_name}-db-subnets" }
}

# The database itself
resource "aws_db_instance" "database" {
  identifier     = "${var.project_name}-db"
  engine         = "mysql"
  engine_version = "8.4"
  instance_class = var.db_instance_class

  # Free tier limits: 20 GB storage and a single data center
  allocated_storage = 20
  storage_type      = "gp2"
  multi_az          = false

  db_name  = var.db_name
  username = var.db_username
  password = var.db_password

  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.database.id]
  publicly_accessible    = false

  # Keeps free tier usage safe and lets "terraform destroy" work cleanly
  backup_retention_period = 0
  skip_final_snapshot     = true
  deletion_protection     = false

  tags = { Name = "${var.project_name}-database" }
}
