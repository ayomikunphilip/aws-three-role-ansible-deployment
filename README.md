# 📚 EpicBook on AWS: Automated Deployment with Terraform and Ansible

> A three-tier style deployment of an online bookstore: infrastructure built with **Terraform**, server configured with **Ansible roles**, database kept private on **Amazon RDS**.

![AWS](https://img.shields.io/badge/AWS-us--east--1-FF9900?logo=amazonwebservices&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-IaC-844FBA?logo=terraform&logoColor=white)
![Ansible](https://img.shields.io/badge/Ansible-Roles%20%2B%20Vault-EE0000?logo=ansible&logoColor=white)
![Nginx](https://img.shields.io/badge/Nginx-Reverse%20Proxy-009639?logo=nginx&logoColor=white)
![Node.js](https://img.shields.io/badge/Node.js-20-339933?logo=nodedotjs&logoColor=white)
![MySQL](https://img.shields.io/badge/RDS%20MySQL-8.4-4479A1?logo=mysql&logoColor=white)

**Author:** Ayomikun Philip Ajayi

> ℹ️ The live AWS infrastructure has been deleted. This repository holds the code I used to build it and the results recorded at the time.

![EpicBook loaded in the browser](docs/evidence/screenshots/screenshot-27.png)

## 🎯 Overview

I wanted a deployment I could rebuild from code instead of clicking through the console. This project takes EpicBook, a bookstore built with Node.js, Express and MySQL, from an empty AWS account to a working website.

- 🏗️ **Terraform** builds the network, server and database
- ⚙️ **Ansible roles** configure the server and deploy the app
- 🔀 **Nginx** forwards web traffic to the app
- ♻️ **PM2** keeps the app running

The EpicBook application code is by [Pravin Mishra](https://github.com/pravinmishraaws/theepicbook). My work in this repository is the infrastructure and deployment automation.

## 🏛️ Architecture

```mermaid
flowchart LR
    user(["🌍 User's browser"])
    control(["💻 Control machine"])

    subgraph vpc["☁️ AWS us-east-1 · VPC 10.0.0.0/16"]
        igw{{"🚪 Internet<br/>gateway"}}
        subgraph public["🌐 Public subnet 10.0.1.0/24"]
            subgraph ec2["🖥️ EC2 t3.micro · Ubuntu 22.04"]
                nginx["🔀 Nginx :80"]
                app["🟢 Node.js :8080<br/>PM2"]
            end
        end
        subgraph private["🔒 Private subnets"]
            rds[("🗄️ RDS MySQL 8.4<br/>10.0.2.0/24<br/>10.0.3.0/24")]
        end
    end

    user -- "HTTP :80" --> igw
    igw --> nginx
    nginx --> app
    app -- "MySQL :3306" --> rds
    control -. "① Terraform provisions" ....-> vpc
    control -. "② Ansible over SSH :22" ....-> ec2
```

**Solid lines** show live user traffic. **Dotted lines** show automation. Security groups allow only the ports shown, with SSH limited to one IP.

## 🧰 Tech Stack

| Area | Tool |
|---|---|
| ☁️ Cloud | AWS (us-east-1) |
| 🏗️ Infrastructure as code | Terraform (AWS provider 5.x) |
| ⚙️ Configuration management | Ansible, Ansible Vault |
| 🔀 Web server | Nginx |
| 🟢 Runtime | Node.js 20, PM2 |
| 🗄️ Database | Amazon RDS for MySQL 8.4 |

## 📦 What Gets Built

### Terraform resources

| Resource | Purpose |
|---|---|
| VPC and internet gateway | Isolated network with internet access |
| Public subnet and route table | Hosts the web server |
| Two private subnets and DB subnet group | Hosts the database across two availability zones |
| Web security group | Allows SSH from one IP and HTTP from anywhere |
| Database security group | Allows MySQL from the web server only |
| Key pair | SSH key-based login |
| EC2 instance (20 GB gp3) | Runs Nginx and the app |
| RDS MySQL instance (20 GB) | Managed database |

**Outputs:** `public_ip`, `admin_user`, `db_host`, `db_name`

### Ansible roles (run in this order)

| Order | Role | Responsibility |
|---|---|---|
| 1 | `common` | Updates apt and installs git, curl, unzip, software-properties-common and mysql-client |
| 2 | `nginx` | Installs Nginx, sets up the reverse proxy, disables the default site and reloads on change |
| 3 | `epicbook` | Installs Node.js, clones the app, installs packages, loads the database and runs the app with PM2 |

## 🗂️ Project Structure

```
epicbook-prod/
├── terraform/aws/
│   ├── providers.tf
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── terraform.tfvars.example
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
├── docs/evidence/
└── README.md
```

## 🔁 Reproduce It Yourself

### ✅ Prerequisites

- An AWS account and a configured AWS CLI
- Terraform 1.5 or newer
- Ansible, plus the collection that provides the npm module:
  ```bash
  ansible-galaxy collection install community.general
  ```
- An SSH key pair at `~/.ssh/id_ed25519` (create one with `ssh-keygen -t ed25519` if you don't have it)

> 💸 These resources can cost money. Check current AWS pricing and destroy them when you finish.

### 1️⃣ Clone the repository

```bash
git clone <this-repository-url> epicbook-prod
cd epicbook-prod
```

### 2️⃣ Provision the infrastructure

```bash
cd terraform/aws
cp terraform.tfvars.example terraform.tfvars
nano terraform.tfvars      # fill in your own values
terraform init
terraform plan
terraform apply
terraform output           # note public_ip and db_host
```

### 3️⃣ Test SSH access

```bash
ssh -i ~/.ssh/id_ed25519 ubuntu@<public_ip> hostname
```

### 4️⃣ Point Ansible at your infrastructure

| File | Set |
|---|---|
| `ansible/inventory.ini` | `ansible_host` and your private key path |
| `ansible/group_vars/web/vars.yml` | `server_name` and `db_host` |

### 5️⃣ Create the Vault file

```bash
cd ../../ansible
ansible-vault create group_vars/web/vault.yml
```

Add this line. The password must match the one in `terraform.tfvars`.

```yaml
vault_db_password: <your database password>
```

### 6️⃣ Run the playbook

```bash
ansible web -i inventory.ini -m ping --ask-vault-pass
ansible-playbook -i inventory.ini site.yml --syntax-check --ask-vault-pass
ansible-playbook -i inventory.ini site.yml --ask-vault-pass
```

### 7️⃣ Verify

```bash
ansible web -i inventory.ini -m command -a "systemctl is-active nginx" --become --ask-vault-pass
ansible web -i inventory.ini -m command -a "pm2 status" --ask-vault-pass
ansible web -i inventory.ini -m command -a "curl -I http://localhost:8080" --ask-vault-pass
curl -I http://<public_ip>
curl -s -X POST http://<public_ip>/api/cart -H "Content-Type: application/json" -d '{"bookId":1}'
curl -s -o /dev/null -w "%{http_code}\n" http://<public_ip>/cart
```

Then open `http://<public_ip>` in your browser. 🎉

### 🧹 Clean up

```bash
cd ../terraform/aws
terraform destroy
```

## 📊 Results

| Check | Result |
|---|---|
| Playbook recap | `ok=22`, `changed=4`, `skipped=1`, `failed=0` |
| Nginx service | `active` |
| PM2 | `epicbook` online, 0 restarts |
| App on port 8080 | `HTTP/1.1 200 OK` |
| Public URL | EpicBook loaded in the browser |
| Cart API | Returned a new cart entry with a book from the database ("28 Summers") |
| Cart page | `200` |

<details>
<summary>📸 <b>See the evidence</b></summary>

### Terraform outputs
![terraform output](docs/evidence/screenshots/screenshot-03.png)

### Ansible play recap with failed=0
![Ansible play recap](docs/evidence/screenshots/screenshot-20.png)

### Cart API reading and writing to the database
![Cart API response](docs/evidence/screenshots/screenshot-25.png)

</details>

[See all 27 screenshots](docs/evidence/README.md)

## 🔐 Security Decisions

- SSH (22) is limited to the control machine's public IP with `/32`
- HTTP (80) is the only port open to the public
- MySQL (3306) accepts traffic from the web security group only
- The database is not publicly accessible
- The database password is a sensitive Terraform variable and is not an output
- The password used by Ansible is encrypted with Ansible Vault
- State files and `terraform.tfvars` are excluded from Git

## 🧩 Challenges I Solved

| Problem | Cause | Fix |
|---|---|---|
| `terraform apply` failed on the key pair | A key pair with the same name already existed in AWS | Gave the key pair a new name |
| SQL import failed with `Unknown database 'bookstore'` | The app's SQL files expect a different database name | Used `sed` to replace the name during import |
| Browser showed the Nginx welcome page | Nginx had not picked up the new site | Reloaded Nginx |

## 🌱 What I Learned

- **Cloud resources outlive your code.** An existing key pair can block a fresh `apply`.
- **Read the application before deploying it.** Its SQL files carried an assumption about the database name.
- **Configuration is not live until the service reloads.** A correct file on disk can still serve the old page.
- **Test beyond the home page.** The cart API call showed the app could really read from and write to the database.

## 🗺️ Next Steps

- [ ] Add a domain and HTTPS
- [ ] Store Terraform state remotely in S3 with locking
- [ ] Move the database password to AWS Secrets Manager (PM2 currently saves it on the server)
- [ ] Turn on database backups, encryption and deletion protection
- [ ] Keep SSH host key checking enabled

## 👋 Let's Connect

🔗 [LinkedIn](https://www.linkedin.com/in/ayomikunphilip) · 📝 [My post about this project](https://www.linkedin.com/posts/ayomikunphilip_dmibypravinmishra-devops-terraform-activity-7507765851127853057-y06p)

⭐ If this helped you, consider starring the repository.
