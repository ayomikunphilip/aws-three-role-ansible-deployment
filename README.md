# EpicBook Deployment on AWS with Terraform and Ansible Roles

**Author:** Ayomikun Philip Ajayi

> The live AWS infrastructure has been deleted. This repository holds the code I used to build it and the results recorded at the time.

## Overview

In this project I automated the deployment of EpicBook, an online bookstore built with Node.js, Express and MySQL, on AWS.

- I used **Terraform** to build the network, server and database.
- I used **Ansible roles** to configure the server and deploy the application.
- I set up **Nginx** to forward web traffic to the app.
- I used **PM2** to keep the app running.

The EpicBook application code is by [Pravin Mishra](https://github.com/pravinmishraaws/theepicbook). This repository covers the infrastructure and deployment automation.

## Live Result

![EpicBook loaded in the browser](docs/evidence/screenshots/screenshot-27.png)

## Architecture

```
            User's browser
                  |
                  | HTTP :80
                  v
 +------------------ AWS VPC 10.0.0.0/16 ------------------+
 |  Public subnet 10.0.1.0/24                              |
 |    EC2 (Ubuntu 22.04, t3.micro)                         |
 |    Nginx :80  ->  Node.js app :8080 (PM2)               |
 |                          |                              |
 |                          | MySQL :3306                  |
 |                          v                              |
 |  Private subnets 10.0.2.0/24 and 10.0.3.0/24            |
 |    Amazon RDS MySQL 8.4                                 |
 +---------------------------------------------------------+
```

## Tech Stack

| Area | Tool |
|---|---|
| Cloud | AWS (us-east-1) |
| Infrastructure as code | Terraform (AWS provider 5.x) |
| Configuration management | Ansible, Ansible Vault |
| Web server | Nginx |
| Runtime | Node.js 20, PM2 |
| Database | Amazon RDS for MySQL 8.4 |

## Project Structure

```
epicbook-prod/
├── terraform/aws/
│   ├── providers.tf
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── terraform.tfvars.example
├── docs/evidence/
├── ansible/
│   ├── ansible.cfg
│   ├── inventory.ini
│   ├── site.yml
│   ├── group_vars/web/
│   │   ├── vars.yml
│   │   └── vault.yml.example
│   └── roles/
│       ├── common/tasks/main.yml
│       ├── nginx/{tasks,handlers,templates}/
│       └── epicbook/{tasks,templates}/
└── README.md
```

## What Terraform Creates

| Resource | Purpose |
|---|---|
| VPC and internet gateway | Private network with internet access |
| Public subnet and route table | Hosts the web server |
| Two private subnets and DB subnet group | Hosts the database in two availability zones |
| Web security group | Allows SSH from one IP and HTTP from anywhere |
| Database security group | Allows MySQL from the web server only |
| Key pair | SSH key-based login |
| EC2 instance (20 GB gp3) | Runs Nginx and the app |
| RDS MySQL instance (20 GB) | Managed database |

**Outputs:** `public_ip`, `admin_user`, `db_host`, `db_name`

## Ansible Roles

| Role | Responsibility |
|---|---|
| `common` | Updates apt and installs git, curl, unzip, software-properties-common and mysql-client |
| `nginx` | Installs Nginx, sets up the reverse proxy, disables the default site and reloads on change |
| `epicbook` | Installs Node.js, clones the app, installs packages, loads the database and runs the app with PM2 |

The roles run in this order: `common`, `nginx`, `epicbook`.

## Prerequisites

- AWS account and configured AWS CLI
- Terraform 1.5 or newer
- Ansible, with the npm module collection: `ansible-galaxy collection install community.general`
- An SSH key pair at `~/.ssh/id_ed25519`

## How to Deploy

### 1. Provision the infrastructure

```bash
cd terraform/aws
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars      # fill in your own values
terraform init
terraform plan
terraform apply
terraform output
```

### 2. Test SSH access

```bash
ssh -i ~/.ssh/id_ed25519 ubuntu@<public_ip> hostname
```

### 3. Update the Ansible values

- `ansible/inventory.ini`: set `ansible_host` and your private key path
- `ansible/group_vars/web/vars.yml`: set `server_name` and `db_host`

### 4. Create the Vault file

```bash
cd ../../ansible
ansible-vault create group_vars/web/vault.yml
```

Add the line `vault_db_password: <your database password>`. It must match the password in `terraform.tfvars`.

### 5. Run the playbook

```bash
ansible web -i inventory.ini -m ping --ask-vault-pass
ansible-playbook -i inventory.ini site.yml --syntax-check --ask-vault-pass
ansible-playbook -i inventory.ini site.yml --ask-vault-pass
```

## Verification

```bash
ansible web -i inventory.ini -m command -a "systemctl is-active nginx" --become --ask-vault-pass
ansible web -i inventory.ini -m command -a "pm2 status" --ask-vault-pass
ansible web -i inventory.ini -m command -a "curl -I http://localhost:8080" --ask-vault-pass
curl -I http://<public_ip>
curl -s -X POST http://<public_ip>/api/cart -H "Content-Type: application/json" -d '{"bookId":1}'
curl -s -o /dev/null -w "%{http_code}\n" http://<public_ip>/cart
```

### Results recorded during the deployment

| Check | Result |
|---|---|
| Playbook recap | `ok=22`, `changed=4`, `skipped=1`, `failed=0` |
| Nginx service | `active` |
| PM2 | `epicbook` online, 0 restarts |
| App on port 8080 | `HTTP/1.1 200 OK` |
| Public URL | EpicBook loaded in the browser (screenshot 27) |
| Cart API | Returned a new cart entry with a book from the database ("28 Summers") |
| Cart page | `200` |

## Key Evidence

### Terraform outputs

![terraform output](docs/evidence/screenshots/screenshot-03.png)

### Ansible play recap with failed=0

![Ansible play recap](docs/evidence/screenshots/screenshot-20.png)

### Cart API reading and writing to the database

![Cart API response](docs/evidence/screenshots/screenshot-25.png)

[See all 27 screenshots](docs/evidence/README.md)

## Security Decisions

- SSH (22) is limited to the controller's public IP with `/32`
- HTTP (80) is the only port open to the public
- MySQL (3306) accepts traffic from the web security group only
- The database is not publicly accessible
- The database password is a sensitive Terraform variable and is not an output
- The password used by Ansible is encrypted with Ansible Vault
- State files and `terraform.tfvars` are excluded from Git

## Challenges I Solved

| Problem | Cause | Fix |
|---|---|---|
| `terraform apply` failed on the key pair | A key pair with the same name already existed in AWS | Gave the key pair a new name |
| SQL import failed with `Unknown database 'bookstore'` | The app's SQL files expect a different database name | Used `sed` to replace the name during import |
| Browser showed the Nginx welcome page | Nginx had not picked up the new site | Reloaded Nginx |

## Production Improvements

- Add a domain and HTTPS
- Store Terraform state remotely in S3 with locking
- Keep the database password in AWS Secrets Manager (PM2 currently saves it on the server)
- Turn on database backups, encryption and deletion protection
- Keep SSH host key checking enabled

## Cleanup

```bash
cd terraform/aws
terraform destroy
```

## Links

- [LinkedIn post about this project](https://www.linkedin.com/posts/ayomikunphilip_dmibypravinmishra-devops-terraform-activity-7507765851127853057-y06p)
- [EpicBook application source by Pravin Mishra](https://github.com/pravinmishraaws/theepicbook)
