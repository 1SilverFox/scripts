#Requires -Version 5.1
param([switch]$Force,[switch]$SkipInstall)
$ErrorActionPreference="Stop"
$ENVFILE=Join-Path $PSScriptRoot ".env.bedrock-claude"
function PromptDefault{param([string]$Msg,[string]$Def="",[switch]$Secret)
$d=if($Def){" [$Def]"}else{""}
if($Secret){$s=Read-Host -Prompt "$Msg$d" -AsSecureString
$p=[Runtime.InteropServices.Marshal]::PtrToStringAuto([Runtime.InteropServices.Marshal]::SecureStringToBSTR($s))
if([string]::IsNullOrWhiteSpace($p)){return $Def};return $p
}else{$r=Read-Host -Prompt "$Msg$d"
if([string]::IsNullOrWhiteSpace($r)){return $Def};return $r}}
function PromptChoice{param([string]$Msg,[string[]]$Opts,[int]$Def=0)
Write-Host "";Write-Host $Msg -ForegroundColor Yellow
for($i=0;$i -lt $Opts.Length;$i++){$m=if($i -eq $Def){"[*]"}else{"[ ]"}
Write-Host "  $($i+1). $m $($Opts[$i])"}
$c=Read-Host -Prompt "Enter choice (1-$($Opts.Length))"
if([string]::IsNullOrWhiteSpace($c)){return $Def};return([int]$c-1)}
function CmdExists{param([string]$C);$null -ne(Get-Command $C -ErrorAction SilentlyContinue)}
Clear-Host
Write-Host "" 
Write-Host "  ======================================================" -ForegroundColor Cyan
Write-Host "     AWS Bedrock + Claude Code Setup Wizard" -ForegroundColor Cyan
Write-Host "  ======================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "=== STEP 0: Prerequisites ===" -ForegroundColor Green
$ok=$true
if(CmdExists "node"){$nv=(node --version) -replace 'v','';$maj=[int]($nv.Split('.')[0])
if($maj -ge 18){Write-Host "  [OK] Node.js $nv" -ForegroundColor Green}
else{Write-Host "  [FAIL] Node.js 18+ required (found $nv)" -ForegroundColor Red;$ok=$false}
}else{Write-Host "  [FAIL] Node.js not found" -ForegroundColor Red;$ok=$false}
if(CmdExists "npm"){Write-Host "  [OK] npm found" -ForegroundColor Green}
else{Write-Host "  [FAIL] npm not found" -ForegroundColor Red;$ok=$false}
if(CmdExists "aws"){Write-Host "  [OK] AWS CLI found" -ForegroundColor Green}
else{Write-Host "  [WARN] AWS CLI not found (optional)" -ForegroundColor Yellow}
if(-not $ok){Write-Host "Install missing prerequisites and re-run." -ForegroundColor Red;exit 1}
Write-Host "";Write-Host "=== STEP 1: AWS Authentication ===" -ForegroundColor Green
$authMethod=PromptChoice "How do you want to authenticate?" @("AWS Profile (from ~/.aws/credentials)","Direct Access Keys","SSO / Identity Center","Already configured (skip)") -Def 0
$regionChoice=PromptChoice "AWS region for Bedrock?" @("us-east-1 (N. Virginia)","us-west-2 (Oregon)","eu-west-1 (Ireland)","ap-northeast-1 (Tokyo)","Custom") -Def 0
$regionMap=@("us-east-1","us-west-2","eu-west-1","ap-northeast-1","")
if($regionChoice -eq 4){$awsRegion=PromptDefault "Enter region" "us-east-1"}else{$awsRegion=$regionMap[$regionChoice]}
$awsProfile="";$awsKeyId="";$awsSecret="";$awsToken=""
$ssoUrl="";$ssoRegion="";$ssoAccount="";$ssoRole=""
switch($authMethod){
0{if(CmdExists "aws"){Write-Host "  Available profiles:" -ForegroundColor Cyan
$profs=aws configure list-profiles 2>$null;if($profs){foreach($p in $profs){Write-Host "    - $p"}}}
$awsProfile=PromptDefault "AWS profile name" "default"}
1{Write-Host "  [WARN] Keys stored in .env file" -ForegroundColor Yellow
$awsKeyId=PromptDefault "AWS Access Key ID"
$awsSecret=PromptDefault "AWS Secret Access Key" -Secret
$awsToken=PromptDefault "Session Token (blank if none)" ""}
2{$ssoUrl=PromptDefault "SSO Start URL" "https://your-org.awsapps.com/start"
$ssoRegion=PromptDefault "SSO Region" $awsRegion
$ssoAccount=PromptDefault "SSO Account ID"
$ssoRole=PromptDefault "SSO Role Name" "PowerUserAccess"
$awsProfile=PromptDefault "Profile name" "bedrock-sso"}
3{Write-Host "  Skipping." -ForegroundColor Cyan}}
Write-Host "";Write-Host "=== STEP 2: Model Selection ===" -ForegroundColor Green
$modelChoice=PromptChoice "Which Claude model?" @("Claude Opus 4 (most capable)","Claude Sonnet 4 (balanced)","Claude Sonnet 3.5 v2 (fast)","Claude Haiku 3.5 (cheapest)","Custom model ID") -Def 0
$modelMap=@("anthropic.claude-opus-4-20250514","anthropic.claude-sonnet-4-20250514","anthropic.claude-3-5-sonnet-20241022-v2:0","anthropic.claude-3-5-haiku-20241022-v1:0","")
if($modelChoice -eq 4){$selectedModel=PromptDefault "Enter full Bedrock model ID"}
else{$selectedModel=$modelMap[$modelChoice]
$cr=PromptChoice "Enable cross-region inference? (adds us. prefix)" @("Yes (recommended)","No") -Def 0
if($cr -eq 0){$selectedModel="us."+$selectedModel}}
Write-Host "";Write-Host "=== STEP 3: Claude Code Installation ===" -ForegroundColor Green
if(-not $SkipInstall){
if(CmdExists "claude"){Write-Host "  [OK] Claude Code already installed" -ForegroundColor Green
$upd=PromptChoice "Update to latest?" @("Yes","No") -Def 1
if($upd -eq 0){npm update -g @anthropic-ai/claude-code}}
else{$inst=PromptChoice "Install Claude Code via npm?" @("Yes","No") -Def 0
if($inst -eq 0){Write-Host "  Installing..." -ForegroundColor Cyan
npm install -g @anthropic-ai/claude-code
if($LASTEXITCODE -eq 0){Write-Host "  [OK] Installed!" -ForegroundColor Green}
else{Write-Host "  [FAIL] Install failed." -ForegroundColor Red}}}}
Write-Host "";Write-Host "=== STEP 4: Generating Config ===" -ForegroundColor Green
$ts=Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$L=[System.Collections.ArrayList]@()
[void]$L.Add("# AWS Bedrock + Claude Code Config")
[void]$L.Add("# Generated: $ts")
[void]$L.Add("")
[void]$L.Add("CLAUDE_CODE_USE_BEDROCK=1")
[void]$L.Add("AWS_REGION=$awsRegion")
[void]$L.Add("AWS_DEFAULT_REGION=$awsRegion")
[void]$L.Add("ANTHROPIC_MODEL=$selectedModel")
switch($authMethod){
0{[void]$L.Add("AWS_PROFILE=$awsProfile")}
1{[void]$L.Add("AWS_ACCESS_KEY_ID=$awsKeyId")
[void]$L.Add("AWS_SECRET_ACCESS_KEY=$awsSecret")
if($awsToken -ne ""){[void]$L.Add("AWS_SESSION_TOKEN=$awsToken")}}
2{[void]$L.Add("AWS_PROFILE=$awsProfile")}}
$ct=$L -join [System.Environment]::NewLine
[System.IO.File]::WriteAllText($ENVFILE,$ct,[System.Text.Encoding]::UTF8)
Write-Host "  [OK] Created: $ENVFILE" -ForegroundColor Green
$gip=Join-Path $PSScriptRoot ".gitignore";$addGI=$true
if(Test-Path $gip){if(([System.IO.File]::ReadAllText($gip)).Contains(".env.bedrock-claude")){$addGI=$false}}
if($addGI){[System.IO.File]::AppendAllText($gip,([System.Environment]::NewLine+".env.bedrock-claude"))
Write-Host "  [OK] Added to .gitignore" -ForegroundColor Green}
if($authMethod -eq 2){
Write-Host "";Write-Host "=== Configuring SSO ===" -ForegroundColor Green
$ad=Join-Path $env:USERPROFILE ".aws"
if(-not(Test-Path $ad)){New-Item -ItemType Directory -Path $ad|Out-Null}
$cp=Join-Path $ad "config"
$S=[System.Collections.ArrayList]@()
[void]$S.Add("");[void]$S.Add("[profile $awsProfile]")
[void]$S.Add("sso_start_url = $ssoUrl");[void]$S.Add("sso_region = $ssoRegion")
[void]$S.Add("sso_account_id = $ssoAccount");[void]$S.Add("sso_role_name = $ssoRole")
[void]$S.Add("region = $awsRegion");[void]$S.Add("output = json")
[System.IO.File]::AppendAllText($cp,($S -join [System.Environment]::NewLine))
Write-Host "  [OK] SSO profile added" -ForegroundColor Green
$ln=PromptChoice "Login to SSO now?" @("Yes","No") -Def 0
if($ln -eq 0){aws sso login --profile $awsProfile}}
Write-Host "";Write-Host "=== STEP 5: Shell Integration ===" -ForegroundColor Green
$sc=PromptChoice "How to load config?" @("Add to PowerShell profile","Create launcher script only","Both","Skip") -Def 2
$envAbs=$ENVFILE;if(Test-Path $ENVFILE){$envAbs=(Resolve-Path $ENVFILE).Path}
if($sc -eq 0 -or $sc -eq 2){
$pp=$PROFILE.CurrentUserCurrentHost;$pd=Split-Path $pp -Parent
if(-not(Test-Path $pd)){New-Item -ItemType Directory -Path $pd -Force|Out-Null}
$skip2=$false
if(Test-Path $pp){if(([System.IO.File]::ReadAllText($pp)).Contains("Bedrock Claude Loader")){$skip2=$true
Write-Host "  [WARN] Already in profile" -ForegroundColor Yellow}}
if(-not $skip2){
$P=[System.Collections.ArrayList]@()
[void]$P.Add("")
[void]$P.Add("# --- Bedrock Claude Loader ---")
[void]$P.Add("function Load-BedrockEnv {")
[void]$P.Add("    `$f = '$envAbs'")
[void]$P.Add("    if (Test-Path `$f) {")
[void]$P.Add("        Get-Content `$f | ForEach-Object {")
[void]$P.Add("            if (`$_ -match '^\s*([^#][^=]+)=(.*)$') {")
[void]$P.Add("                [System.Environment]::SetEnvironmentVariable(`$matches[1].Trim(), `$matches[2].Trim(), 'Process')")
[void]$P.Add("            }")
[void]$P.Add("        }")
[void]$P.Add("    }")
[void]$P.Add("}")
[void]$P.Add("function claude-bedrock { Load-BedrockEnv; claude `$args }")
[void]$P.Add("Load-BedrockEnv")
[void]$P.Add("# --- End Bedrock Claude Loader ---")
[System.IO.File]::AppendAllText($pp,($P -join [System.Environment]::NewLine))
Write-Host "  [OK] Added to: $pp" -ForegroundColor Green}}
if($sc -eq 1 -or $sc -eq 2){
$lp=Join-Path $PSScriptRoot "claude-bedrock.ps1"
$B=[System.Collections.ArrayList]@()
[void]$B.Add("# Claude Code Bedrock Launcher")
[void]$B.Add("`$f = '$envAbs'")
[void]$B.Add("if (Test-Path `$f) {")
[void]$B.Add("    Get-Content `$f | ForEach-Object {")
[void]$B.Add("        if (`$_ -match '^\s*([^#][^=]+)=(.*)$') {")
[void]$B.Add("            [System.Environment]::SetEnvironmentVariable(`$matches[1].Trim(), `$matches[2].Trim(), 'Process')")
[void]$B.Add("        }")
[void]$B.Add("    }")
[void]$B.Add("    Write-Host '[OK] Loaded' -ForegroundColor Green")
[void]$B.Add("    Write-Host `"  Region: `$env:AWS_REGION`" -ForegroundColor Cyan")
[void]$B.Add("    Write-Host `"  Model:  `$env:ANTHROPIC_MODEL`" -ForegroundColor Cyan")
[void]$B.Add("} else { Write-Host '[FAIL] Env file not found' -ForegroundColor Red; exit 1 }")
[void]$B.Add("claude `$args")
[System.IO.File]::WriteAllText($lp,($B -join [System.Environment]::NewLine),[System.Text.Encoding]::UTF8)
Write-Host "  [OK] Launcher: $lp" -ForegroundColor Green
$bp=Join-Path $PSScriptRoot "claude-bedrock.bat"
$bc="@echo off"+[System.Environment]::NewLine+'pwsh -NoProfile -ExecutionPolicy Bypass -File "%~dp0claude-bedrock.ps1" %*'
[System.IO.File]::WriteAllText($bp,$bc,[System.Text.Encoding]::ASCII)
Write-Host "  [OK] Batch: $bp" -ForegroundColor Green}
Write-Host "";Write-Host "=== STEP 6: Verification ===" -ForegroundColor Green
if(Test-Path $ENVFILE){Get-Content $ENVFILE|ForEach-Object{
if($_ -match '^\s*([^#][^=]+)=(.*)$'){[System.Environment]::SetEnvironmentVariable($matches[1].Trim(),$matches[2].Trim(),"Process")}}}
Write-Host "  CLAUDE_CODE_USE_BEDROCK = $env:CLAUDE_CODE_USE_BEDROCK"
Write-Host "  AWS_REGION             = $env:AWS_REGION"
Write-Host "  ANTHROPIC_MODEL        = $env:ANTHROPIC_MODEL"
if($env:AWS_PROFILE){Write-Host "  AWS_PROFILE            = $env:AWS_PROFILE"}
if(CmdExists "aws"){Write-Host "  Testing AWS..." -ForegroundColor Cyan
try{$id=((aws sts get-caller-identity --output json 2>&1) -join "")|ConvertFrom-Json
Write-Host "  [OK] Identity: $($id.Arn)" -ForegroundColor Green}catch{Write-Host "  [WARN] Could not verify creds" -ForegroundColor Yellow}}
if(CmdExists "claude"){Write-Host "  [OK] Claude Code ready!" -ForegroundColor Green}
else{Write-Host "  [WARN] claude not in PATH - restart terminal" -ForegroundColor Yellow}
Write-Host "";Write-Host "  ======================================================" -ForegroundColor Cyan
Write-Host "     Setup Complete!" -ForegroundColor Cyan
Write-Host "  ======================================================" -ForegroundColor Cyan
Write-Host "  Usage:" -ForegroundColor White
Write-Host "    New terminal:   claude" -ForegroundColor White
Write-Host "    This terminal:  .\claude-bedrock.ps1" -ForegroundColor White
Write-Host ""
$go=PromptChoice "Launch Claude Code now?" @("Yes","No") -Def 0
if($go -eq 0){claude}