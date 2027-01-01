# Instalacia KAI Mayday iba pre aktualneho pouzivatela, bez prav spravcu.
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$Z = Split-Path -Parent $MyInvocation.MyCommand.Path
$C = Join-Path $env:LOCALAPPDATA 'KAI Mayday'
function Krok($t) { Write-Host ''; Write-Host "== $t" -ForegroundColor Cyan }
function Over($t) { if ($LASTEXITCODE -ne 0) { throw $t } }
try {
  if (-not [Environment]::Is64BitOperatingSystem) { throw 'Treba 64-bitovy Windows 10 alebo 11.' }
  $volne = (Get-PSDrive -Name $C.Substring(0,1)).Free / 1GB
  if ($volne -lt 12) { throw ("Na disku je volnych iba {0:N0} GB, treba aspon 12 GB." -f $volne) }
  if (Get-Process pythonw -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$C\*" }) { throw 'KAI Mayday je spusteny. Zavri jeho okno a spusti instalaciu znova.' }

  Krok '1/5 Kopirujem subory'
  New-Item -ItemType Directory -Force -Path $C | Out-Null
  Copy-Item -Path (Join-Path $Z 'aplikacia\*') -Destination $C -Recurse -Force

  Krok '2/5 Stahujem nastroj uv 0.14.0 a overujem kontrolny sucet'
  $env:UV_PYTHON_INSTALL_DIR = Join-Path $C 'python'; $env:UV_CACHE_DIR = Join-Path $C 'cache'
  $uvdir = Join-Path $C 'uv-0.14.0'; $uv = Join-Path $uvdir 'uv.exe'
  if (-not (Test-Path $uv)) {
    $z = Join-Path $env:TEMP 'kai-mayday-uv.zip'
    Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/astral-sh/uv/releases/download/0.14.0/uv-x86_64-pc-windows-msvc.zip' -OutFile $z
    $h = (Get-FileHash -Algorithm SHA256 -Path $z).Hash
    if ($h -ne '4599e5fcab7f4eb1c1524c2ead0a95f825971b5d32015cdc22477193b4b7e27f') { Remove-Item $z; throw 'Kontrolny sucet nastroja uv nesedi, nic sa nespustilo.' }
    Expand-Archive -Path $z -DestinationPath $uvdir -Force; Remove-Item $z
    if (-not (Test-Path $uv)) { throw 'Nastroj uv sa nepodarilo rozbalit.' }
  }

  Krok '3/5 Python a kniznice (niekolko GB, trva to)'
  $py = Join-Path $C 'venv\Scripts\python.exe'
  if (-not (Test-Path $py)) { & $uv venv (Join-Path $C 'venv') --python 3.11 --managed-python; Over 'Python sa nepodarilo pripravit.' }
  # PyTorch ma podla karty rozne subory, preto ma pevnu verziu bez suctu; vsetko ostatne sa overuje suctom
  & $uv pip install --python $py --torch-backend=auto --no-deps 'torch==2.14.1'; Over 'PyTorch sa nepodarilo nainstalovat.'
  & $uv pip install --python $py --no-deps --require-hashes --only-binary :all: --find-links (Join-Path $C 'kolesa') -r (Join-Path $C 'poziadavky_sucty.txt'); Over 'Kniznice sa nepodarilo nainstalovat.'
  & $uv cache clean | Out-Null

  Krok '4/5 Model prepisu (1,5 GB) a skuska rychlosti'
  $env:PYTHONUTF8 = '1'
  & $py (Join-Path $C 'pripravit.py'); Over 'Model sa nepodarilo pripravit.'

  Krok '5/5 Odkazy na ploche a v ponuke Start'
  $sh = New-Object -ComObject WScript.Shell
  foreach ($d in @([Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs'))) {
    $o = $sh.CreateShortcut((Join-Path $d 'KAI Mayday.lnk'))
    $o.TargetPath = Join-Path $C 'venv\Scripts\pythonw.exe'; $o.Arguments = '-X utf8 "' + (Join-Path $C 'okno.py') + '"'; $o.WorkingDirectory = $C; $o.Save()
  }
  Write-Host ''; Write-Host 'Hotovo. Spustam KAI Mayday, najprv sa nauci tvoj hlas.' -ForegroundColor Green
  Start-Process -FilePath (Join-Path $C 'venv\Scripts\pythonw.exe') -ArgumentList @('-X', 'utf8', ('"' + (Join-Path $C 'okno.py') + '"')) -WorkingDirectory $C
} catch {
  Write-Host ''; Write-Host "Instalacia sa nedokoncila: $($_.Exception.Message)" -ForegroundColor Red
  Write-Host 'Nic sa nepokazilo, mozes ju spustit znova, pokracuje tam, kde skoncila.'
  exit 1
}
