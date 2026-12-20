param(
  [string]$Server = 'https://ukmhubunand-production.up.railway.app/api/v1',
  [string]$Nim,
  [string]$Password
)

$ErrorActionPreference = 'Stop'
$next = @{
  menunggu  = @('seleksi')
  seleksi   = @('wawancara', 'ditolak')
  wawancara = @('diterima', 'ditolak')
}

function Invoke-Api([string]$Method, [string]$Path, $Body, [string]$Token) {
  $headers = @{ Accept = 'application/json' }
  if ($Token) { $headers.Authorization = "Bearer $Token" }
  $params = @{ Method = $Method; Uri = "$Server$Path"; Headers = $headers }
  if ($null -ne $Body) {
    $json = $Body | ConvertTo-Json -Compress
    $params.Body = [System.Text.Encoding]::UTF8.GetBytes($json)
    $params.ContentType = 'application/json; charset=utf-8'
  }
  try {
    return Invoke-RestMethod @params
  } catch {
    $detail = $_.ErrorDetails.Message
    if ($detail) {
      try { $detail = ($detail | ConvertFrom-Json).error.message } catch {}
    } else { $detail = $_.Exception.Message }
    throw "Server menolak ($Method $Path): $detail"
  }
}

function Select-Number([string]$Prompt, [int]$Max) {
  $raw = Read-Host $Prompt
  if (-not $raw) { return 0 }
  $n = 0
  if ([int]::TryParse($raw, [ref]$n) -and $n -ge 1 -and $n -le $Max) { return $n }
  Write-Host 'Nomor tidak valid.' -ForegroundColor Yellow
  return -1
}

if (-not $Nim) { $Nim = Read-Host 'NIM atau email akun pengurus' }
if (-not $Password) {
  $secure = Read-Host 'Kata sandi' -AsSecureString
  $Password = [Runtime.InteropServices.Marshal]::PtrToStringAuto(
    [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure))
}

$login = Invoke-Api POST '/auth/login' @{ identifier = $Nim; password = $Password }
$token = $login.data.token
Write-Host "Masuk sebagai $($login.data.user.nama). Pengurus: $(($login.data.user.managed_ukm | ForEach-Object name) -join ', ')" -ForegroundColor Green

$oprecs = @((Invoke-Api GET '/admin/posts?category=oprec&limit=50' $null $token).data)
if ($oprecs.Count -eq 0) {
  Write-Host 'Akun ini tidak mengelola oprec apa pun.' -ForegroundColor Yellow
  exit
}

while ($true) {
  Write-Host ''
  Write-Host 'Oprec yang kamu kelola:'
  for ($i = 0; $i -lt $oprecs.Count; $i++) {
    Write-Host ("[{0}] {1} - {2}" -f ($i + 1), $oprecs[$i].ukm.name, $oprecs[$i].title)
  }
  $o = Select-Number 'Pilih oprec (Enter untuk keluar)' $oprecs.Count
  if ($o -eq 0) { break }
  if ($o -lt 0) { continue }
  $oprec = $oprecs[$o - 1]

  while ($true) {
    $regs = @((Invoke-Api GET "/admin/oprec/$($oprec.id)/registrations?limit=50" $null $token).data)
    $active = @($regs | Where-Object { $next.ContainsKey($_.status) })
    Write-Host ''
    if ($active.Count -eq 0) {
      Write-Host "Tidak ada pendaftar $($oprec.ukm.name) yang statusnya masih bisa diubah." -ForegroundColor Yellow
      break
    }
    Write-Host "Pendaftar $($oprec.ukm.name):"
    for ($i = 0; $i -lt $active.Count; $i++) {
      $r = $active[$i]
      Write-Host ("[{0}] {1} (NIM {2}, akun {3})  status: {4}" -f ($i + 1), $r.full_name, $r.nim, $r.user.nama, $r.status)
    }
    $p = Select-Number 'Pilih pendaftar (Enter untuk kembali ke daftar oprec)' $active.Count
    if ($p -eq 0) { break }
    if ($p -lt 0) { continue }
    $reg = $active[$p - 1]

    $options = $next[$reg.status]
    for ($i = 0; $i -lt $options.Count; $i++) { Write-Host ("  [{0}] {1}" -f ($i + 1), $options[$i]) }
    $c = Select-Number 'Ubah ke status nomor (Enter untuk batal)' $options.Count
    if ($c -le 0) { continue }
    $note = Read-Host 'Catatan untuk pendaftar (boleh kosong)'

    $body = @{ status = $options[$c - 1] }
    if ($note) { $body.note = $note }
    $result = Invoke-Api PATCH "/admin/registrations/$($reg.id)/status" $body $token
    Write-Host ("Status {0} sekarang: {1}. Notifikasi dikirim ke HP pemilik akun {2} dalam 5-10 detik." -f $reg.full_name, $result.data.status, $reg.user.nama) -ForegroundColor Green
  }
}
