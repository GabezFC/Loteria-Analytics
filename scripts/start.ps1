# Sobe o Cassino no Windows (PowerShell 5.1+ ou 7+). Requer Docker Desktop em execução.
# Idempotente: pode ser executado quantas vezes quiser. Não apaga volumes nem dados.
$ErrorActionPreference = 'Stop'
$OutputEncoding = New-Object System.Text.UTF8Encoding $false  # stdin UTF-8 para o psql
Set-Location (Join-Path $PSScriptRoot '..')

function Invoke-Native {
    param([Parameter(Mandatory)][string]$Cmd, [string[]]$Arguments = @(), $InputText = $null)
    if ($null -ne $InputText) { $out = $InputText | & $Cmd @Arguments } else { $out = & $Cmd @Arguments }
    if ($LASTEXITCODE -ne 0) { throw "Falha: $Cmd $($Arguments -join ' ')" }
    $out
}

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw 'Docker não encontrado. Instale o Docker Desktop.' }
docker info *> $null
if ($LASTEXITCODE -ne 0) { throw 'O Docker não está em execução. Inicie o Docker Desktop e tente de novo.' }

# 1) .env com senhas aleatórias, somente se ainda não existir.
if (-not (Test-Path .env)) {
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    function New-Secret { $b = New-Object byte[] 24; $rng.GetBytes($b); -join ($b | ForEach-Object { $_.ToString('x2') }) }
    $lines = 'POSTGRES_PASSWORD','API_PASSWORD','WORKER_PASSWORD','INSPECT_PASSWORD' | ForEach-Object { "$_=$(New-Secret)" }
    [IO.File]::WriteAllText((Join-Path (Get-Location) '.env'), (($lines -join "`n") + "`n"), (New-Object Text.UTF8Encoding $false))
    Write-Host 'Criado .env com senhas aleatórias (fica só nesta máquina).'
}
Invoke-Native docker @('compose','config','--quiet') | Out-Null

# 2) Banco primeiro (o init só roda em volume novo).
Invoke-Native docker @('compose','up','-d','--build','--wait','postgres') | Out-Null
$psql = @('compose','exec','-T','postgres','psql','-X','-U','postgres','-d','cassino','-v','ON_ERROR_STOP=1')

# 3) O .env é a fonte da verdade das senhas dos papéis (corrige volumes criados com outro .env).
$sync = @"
ALTER ROLE cassino_api PASSWORD :'api';
ALTER ROLE cassino_worker PASSWORD :'worker';
ALTER ROLE cassino_inspect PASSWORD :'inspect';
"@
Invoke-Native docker @('compose','exec','-T','postgres','sh','-c',
    'psql -X -U postgres -d cassino -v ON_ERROR_STOP=1 -q -v api="$API_PASSWORD" -v worker="$WORKER_PASSWORD" -v inspect="$INSPECT_PASSWORD"') -InputText $sync | Out-Null

# 4) Migrations 002..006, na ordem, registradas em schema_migration.
function Get-Scalar($sql) { (Invoke-Native docker ($psql + @('-Atqc', $sql)) | Out-String).Trim() }
$installed = @()
if ((Get-Scalar "SELECT to_regclass('public.schema_migration') IS NOT NULL") -eq 't') {
    $installed = (Get-Scalar 'SELECT string_agg(name, '','') FROM schema_migration') -split ','
}
foreach ($f in Get-ChildItem infra/postgres -Filter '00[2-6]-*.sql' | Sort-Object Name) {
    $name = $f.BaseName
    if ($installed -contains $name) { continue }
    # A 002 só é registrada pela 003; se a tabela já existe, não repetir.
    if ($name -eq '002-ingest' -and (Get-Scalar "SELECT to_regclass('public.lottery_draw') IS NOT NULL") -eq 't') { continue }
    Write-Host "Aplicando migration $name"
    Invoke-Native docker ($psql + @('-q','-f','-')) -InputText (Get-Content $f.FullName -Raw -Encoding UTF8) | Out-Null
}

# 5) Restante da stack.
Invoke-Native docker @('compose','up','-d','--build','--wait') | Out-Null
docker compose ps
Write-Host "`nPronto.`n  Dashboard:   http://localhost:3000`n  CloudBeaver: http://localhost:8978  (opcional, acesso ao banco)"
