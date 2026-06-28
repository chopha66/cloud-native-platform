# ---------------------------------------------------------------------------
# Cloud Native Platform - PowerShell Script
# Usage: .\infra.ps1 infra-up -EnvName dev
# ---------------------------------------------------------------------------

param(
    [Parameter(Position = 0)]
    [string]$Command = "help",

    [string]$EnvName = "dev"
)

$ErrorActionPreference = "Stop"

$TF_DIR   = "infra\terraform\environments\$EnvName"
$CLUSTER  = "cnp-$EnvName"
$REGION   = "ap-northeast-2"

function Show-Help {
    Write-Host ""
    Write-Host "Available commands:" -ForegroundColor Cyan
    Write-Host "  help            Show this help"
    Write-Host "  infra-init      Initialize Terraform for target environment"
    Write-Host "  infra-plan      Plan infrastructure changes"
    Write-Host "  infra-up        Provision infrastructure (VPC + EKS + IAM)"
    Write-Host "  infra-down      Destroy all infrastructure"
    Write-Host "  infra-cost      Estimate infrastructure cost"
    Write-Host "  kubeconfig      Configure kubectl for target environment"
    Write-Host "  install-addons  Install cluster addons via Helm"
    Write-Host "  clean           Remove local Terraform state and cache"
    Write-Host ""
    Write-Host "Example: .\infra.ps1 infra-up -EnvName dev" -ForegroundColor Yellow
    Write-Host ""
}

function Invoke-InfraInit {
    Write-Host ">>> Initializing Terraform for $EnvName..." -ForegroundColor Yellow
    Push-Location $TF_DIR
    try {
        terraform init
        if ($LASTEXITCODE -ne 0) { throw "terraform init failed" }
    } finally {
        Pop-Location
    }
}

function Invoke-InfraPlan {
    Write-Host ">>> Planning $EnvName infrastructure..." -ForegroundColor Yellow
    Push-Location $TF_DIR
    try {
        terraform plan -var-file="terraform.tfvars" -out="tfplan"
        if ($LASTEXITCODE -ne 0) { throw "terraform plan failed" }
    } finally {
        Pop-Location
    }
}

function Invoke-InfraUp {
    Invoke-InfraInit
    Write-Host ">>> Provisioning $EnvName infrastructure..." -ForegroundColor Yellow
    Push-Location $TF_DIR
    try {
        terraform apply -var-file="terraform.tfvars" -auto-approve
        if ($LASTEXITCODE -ne 0) { throw "terraform apply failed" }
    } finally {
        Pop-Location
    }
    Write-Host ">>> $EnvName infrastructure is up!" -ForegroundColor Green
    Invoke-Kubeconfig
}

function Invoke-InfraDown {
    Write-Host ">>> WARNING: Destroying $EnvName infrastructure in 10 seconds..." -ForegroundColor Red
    Write-Host ">>> Press Ctrl+C to cancel" -ForegroundColor Red
    Start-Sleep -Seconds 10
    Push-Location $TF_DIR
    try {
        terraform destroy -var-file="terraform.tfvars" -auto-approve
        if ($LASTEXITCODE -ne 0) { throw "terraform destroy failed" }
    } finally {
        Pop-Location
    }
    Write-Host ">>> $EnvName infrastructure destroyed." -ForegroundColor Yellow
}

function Invoke-InfraCost {
    infracost breakdown --path=$TF_DIR --terraform-var-file="$TF_DIR\terraform.tfvars"
}

function Invoke-Kubeconfig {
    Write-Host ">>> Configuring kubectl for $CLUSTER..." -ForegroundColor Yellow
    aws eks update-kubeconfig --region $REGION --name $CLUSTER --alias $CLUSTER
    if ($LASTEXITCODE -ne 0) { throw "kubeconfig update failed" }
    Write-Host ">>> kubectl configured. Current context: $CLUSTER" -ForegroundColor Green
    kubectl cluster-info
}

function Invoke-InstallAddons {
    Write-Host ">>> Installing addons on $CLUSTER..." -ForegroundColor Yellow
    & ".\scripts\install-addons.sh" $EnvName
}

function Invoke-Clean {
    Get-ChildItem -Path "infra\terraform" -Directory -Recurse -Filter ".terraform" |
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
    Get-ChildItem -Path "infra\terraform" -Recurse -Filter "*.tfplan" |
            Remove-Item -Force -ErrorAction SilentlyContinue
    Get-ChildItem -Path "infra\terraform" -Recurse -Filter ".terraform.lock.hcl" |
            Remove-Item -Force -ErrorAction SilentlyContinue
    Write-Host ">>> Cleaned up local Terraform files." -ForegroundColor Green
}

switch ($Command) {
    "help"           { Show-Help }
    "infra-init"     { Invoke-InfraInit }
    "infra-plan"     { Invoke-InfraPlan }
    "infra-up"       { Invoke-InfraUp }
    "infra-down"     { Invoke-InfraDown }
    "infra-cost"     { Invoke-InfraCost }
    "kubeconfig"     { Invoke-Kubeconfig }
    "install-addons" { Invoke-InstallAddons }
    "clean"          { Invoke-Clean }
    default          { Show-Help }
}