<powershell>
# ============================================================
# Phase A — DC Promotion Bootstrap
# DSRM password retrieved from CyberArk Conjur Cloud
# via AWS IAM authenticator
# ============================================================
$ErrorActionPreference = "Stop"

$DomainName      = "${domain_name}"
$NetBIOSName     = "${netbios_name}"
$Hostname        = "${hostname}"
$ConjurUrl       = "${conjur_url}"
$ConjurAccount   = "${conjur_account}"
$ConjurAuthnId   = "${conjur_authn_id}"
$ConjurSecretPath = "${conjur_secret_path}"
$Region          = "${aws_region}"
$LogPath         = "C:\DC-Bootstrap"

New-Item -Path $LogPath -ItemType Directory -Force
Start-Transcript -Path "$LogPath\phase-a.log"

# ----- 1. Set hostname -----
Rename-Computer -NewName $Hostname -Force
Write-Output "Hostname set to $Hostname"

# ----- 2. Point DNS to loopback -----
$adapter = Get-NetAdapter | Where-Object { $_.Status -eq 'Up' } | Select-Object -First 1
Set-DnsClientServerAddress -InterfaceIndex $adapter.InterfaceIndex `
    -ServerAddresses ("127.0.0.1", "169.254.169.253")

# ----- 3. Install AD DS role -----
Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
Write-Output "AD DS feature installed"

# ----- 4. Retrieve DSRM password from Conjur Cloud -----

# Force TLS 1.2 (Conjur Cloud requires it)
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Get-ConjurSecret {
    param(
        [string]$ConjurUrl,
        [string]$ConjurAccount,
        [string]$AuthnId,
        [string]$SecretPath,
        [string]$Region
    )

    # --- Step 1: Get IAM role credentials from IMDS v2 ---
    $tokenUri  = "http://169.254.169.254/latest/api/token"
    $imdsToken = Invoke-RestMethod -Uri $tokenUri -Method PUT `
        -Headers @{ "X-aws-ec2-metadata-token-ttl-seconds" = "60" }

    $metaHeaders = @{ "X-aws-ec2-metadata-token" = $imdsToken }

    $roleName = Invoke-RestMethod `
        -Uri "http://169.254.169.254/latest/meta-data/iam/security-credentials/" `
        -Headers $metaHeaders

    $creds = Invoke-RestMethod `
        -Uri "http://169.254.169.254/latest/meta-data/iam/security-credentials/$roleName" `
        -Headers $metaHeaders

    $accessKey    = $creds.AccessKeyId
    $secretKey    = $creds.SecretAccessKey
    $sessionToken = $creds.Token

    # --- Step 2: Build a signed STS GetCallerIdentity request ---
    # Conjur's IAM authenticator expects the signed request components
    $stsHost    = "sts.amazonaws.com"
    $stsUri     = "https://$stsHost/"
    $stsBody    = "Action=GetCallerIdentity&Version=2011-06-15"
    $dateStamp  = (Get-Date).ToUniversalTime().ToString("yyyyMMdd")
    $amzDate    = (Get-Date).ToUniversalTime().ToString("yyyyMMddTHHmmssZ")

    # AWS Signature V4 signing
    function HmacSHA256([byte[]]$Key, [string]$Data) {
        $hmac = New-Object System.Security.Cryptography.HMACSHA256
        $hmac.Key = $Key
        return $hmac.ComputeHash([Text.Encoding]::UTF8.GetBytes($Data))
    }

    function HashSHA256([string]$Data) {
        $sha = [System.Security.Cryptography.SHA256]::Create()
        $hash = $sha.ComputeHash([Text.Encoding]::UTF8.GetBytes($Data))
        return ($hash | ForEach-Object { $_.ToString("x2") }) -join ''
    }

    $payloadHash = HashSHA256 $stsBody
    $credentialScope = "$dateStamp/$Region/sts/aws4_request"

    $canonicalHeaders = "content-type:application/x-www-form-urlencoded`n" +
                        "host:$stsHost`n" +
                        "x-amz-date:$amzDate`n" +
                        "x-amz-security-token:$sessionToken`n"
    $signedHeaders = "content-type;host;x-amz-date;x-amz-security-token"

    $canonicalRequest = "POST`n/`n`n$canonicalHeaders`n$signedHeaders`n$payloadHash"
    $canonicalRequestHash = HashSHA256 $canonicalRequest

    $stringToSign = "AWS4-HMAC-SHA256`n$amzDate`n$credentialScope`n$canonicalRequestHash"

    # Derive signing key
    $kSecret  = [Text.Encoding]::UTF8.GetBytes("AWS4$secretKey")
    $kDate    = HmacSHA256 $kSecret $dateStamp
    $kRegion  = HmacSHA256 $kDate $Region
    $kService = HmacSHA256 $kRegion "sts"
    $kSigning = HmacSHA256 $kService "aws4_request"

    $signatureBytes = HmacSHA256 $kSigning $stringToSign
    $signature = ($signatureBytes | ForEach-Object { $_.ToString("x2") }) -join ''

    $authHeader = "AWS4-HMAC-SHA256 Credential=$accessKey/$credentialScope, " +
                  "SignedHeaders=$signedHeaders, Signature=$signature"

    # --- Step 3: Authenticate to Conjur IAM authenticator ---
    # Build the signed headers object that Conjur expects
    $conjurAuthBody = @{
        "host"                 = $stsHost
        "x-amz-date"           = $amzDate
        "x-amz-security-token" = $sessionToken
        "authorization"        = $authHeader
    } | ConvertTo-Json

    # URL-encode the host identity (the IAM role ARN is resolved by Conjur)
    $authnUrl = "$ConjurUrl/authn-iam/$AuthnId/$ConjurAccount/authenticate"

    $tokenResponse = Invoke-RestMethod -Uri $authnUrl -Method POST `
        -ContentType "application/json" `
        -Body $conjurAuthBody

    # The response is a short-lived access token (JSON or base64 depending on version)
    if ($tokenResponse -is [string]) {
        $conjurToken = [Convert]::ToBase64String(
            [Text.Encoding]::UTF8.GetBytes($tokenResponse)
        )
    } else {
        $conjurToken = [Convert]::ToBase64String(
            [Text.Encoding]::UTF8.GetBytes(($tokenResponse | ConvertTo-Json -Compress))
        )
    }

    # --- Step 4: Retrieve the secret ---
    $encodedPath = [uri]::EscapeDataString($SecretPath)
    $secretUrl   = "$ConjurUrl/secrets/$ConjurAccount/variable/$encodedPath"

    $secret = Invoke-RestMethod -Uri $secretUrl -Method GET `
        -Headers @{ "Authorization" = "Token token=`"$conjurToken`"" }

    return $secret
}

# Retrieve with retry logic
$maxRetries = 5
$dsrmPlain  = $null

for ($i = 1; $i -le $maxRetries; $i++) {
    try {
        $dsrmPlain = Get-ConjurSecret `
            -ConjurUrl    $ConjurUrl `
            -ConjurAccount $ConjurAccount `
            -AuthnId      $ConjurAuthnId `
            -SecretPath   $ConjurSecretPath `
            -Region       $Region

        if ($dsrmPlain) {
            Write-Output "DSRM password retrieved from Conjur Cloud (attempt $i)"
            break
        }
    } catch {
        Write-Warning "Conjur retrieval attempt $i failed: $_"
    }
    Start-Sleep -Seconds (10 * $i)
}

if (-not $dsrmPlain) {
    Write-Error "FATAL: Could not retrieve DSRM password from Conjur after $maxRetries attempts"
    Stop-Transcript
    exit 1
}

$dsrmSecure = ConvertTo-SecureString $dsrmPlain -AsPlainText -Force

# Scrub plaintext from memory
Remove-Variable dsrmPlain -ErrorAction SilentlyContinue
[System.GC]::Collect()

# ----- 5. Promote to Domain Controller -----
Write-Output "Starting AD DS Forest installation for $DomainName"
Install-ADDSForest `
    -DomainName $DomainName `
    -DomainNetBIOSName $NetBIOSName `
    -SafeModeAdministratorPassword $dsrmSecure `
    -InstallDNS `
    -DatabasePath "C:\Windows\NTDS" `
    -LogPath "C:\Windows\NTDS" `
    -SysvolPath "C:\Windows\SYSVOL" `
    -NoRebootOnCompletion:$false `
    -Force

Stop-Transcript
</powershell>