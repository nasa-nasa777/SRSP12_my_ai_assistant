# Adds INTERNET permission and allows plain HTTP (local backend) on Android.
$p = Join-Path $PSScriptRoot '..\my_ai_assistant\android\app\src\main\AndroidManifest.xml'
if (-not (Test-Path $p)) { Write-Output "Manifest not found: $p"; exit 0 }
$c = [IO.File]::ReadAllText($p)
if ($c -notmatch 'android.permission.INTERNET') {
  $c = $c -replace '(<manifest[^>]*>)', "`$1`r`n    <uses-permission android:name=`"android.permission.INTERNET`"/>"
}
if ($c -notmatch 'usesCleartextTraffic') {
  $c = $c -replace '<application', '<application android:usesCleartextTraffic="true"'
}
[IO.File]::WriteAllText($p, $c)
Write-Output "Manifest patched"
